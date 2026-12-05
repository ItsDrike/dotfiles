#!/usr/bin/env bash
# One private, short-lived recording per helper process.
set -u
umask 077
if [[ -z ${XDG_RUNTIME_DIR:-} ]] || ! dir=$(mktemp -d "$XDG_RUNTIME_DIR/quickshell-mic.XXXXXXXX"); then
  printf 'ERROR Cannot create private runtime directory\n'
  exit 1
fi
child=
child_signal=INT
cleanup() {
  if [[ -n $child ]]; then
    kill -CONT "$child" 2>/dev/null || :
    kill -"$child_signal" "$child" 2>/dev/null || :
    wait "$child" 2>/dev/null || :
  fi
  rm -rf -- "$dir"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

ffmpeg -hide_banner -loglevel error -nostdin -f pulse -i "$1" \
  -filter_complex '[0:a]asplit=2[record][meter];[meter]aresample=48000,asetnsamples=n=4800:p=0,astats=metadata=1:reset=1:measure_perchannel=none:measure_overall=Peak_level,ametadata=mode=print:key=lavfi.astats.Overall.Peak_level:file='"'"'pipe\:1'"'"':direct=1[levels]' \
  -map '[record]' -c:a pcm_s16le "$dir/recording.wav" -map '[levels]' -f null - &
child=$!
while kill -0 "$child" 2>/dev/null; do
  if IFS= read -r -t 0.1 command; then
    case $command in
      stop) kill -INT "$child" 2>/dev/null || : ;;
      quit) exit 0 ;;
    esac
  fi
done
wait "$child"
status=$?
child=
# ffmpeg reports 255 when interrupted after writing its WAV trailer.
if [[ $status != 0 && $status != 255 ]] || [[ ! -s $dir/recording.wav ]]; then
  printf 'ERROR Recording failed\n'
  exit 1
fi
printf 'READY %s\n' "$dir/recording.wav"
while IFS= read -r command; do
  case $command in
    play)
      child_signal=TERM
      pw-play "$dir/recording.wav" </dev/null &
      child=$!
      paused=false
      printf 'PLAYING\n'
      while kill -0 "$child" 2>/dev/null; do
        if IFS= read -r -t 0.1 command; then
          case $command in
            pause)
              if [[ $paused == false ]] && kill -STOP "$child" 2>/dev/null; then
                paused=true
                printf 'PAUSED\n'
              fi ;;
            resume)
              if [[ $paused == true ]] && kill -CONT "$child" 2>/dev/null; then
                paused=false
                printf 'PLAYING\n'
              fi ;;
            quit) exit 0 ;;
          esac
        else
          status=$?
          (( status > 128 )) || exit 0
        fi
      done
      wait "$child"
      status=$?
      child=
      if [[ $status != 0 ]]; then printf 'ERROR Playback failed\n'; else printf 'READY %s\n' "$dir/recording.wav"; fi
      ;;
    quit) exit 0 ;;
  esac
done
