# Audio/video processing tools; also used by the Quickshell microphone meter.
AddPackage ffmpeg

# Versatile media player for local audio/video files and network streams.
AddPackage mpv
# MPRIS plugin so playerctl and media keys can control MPV.
AddPackage mpv-mpris

# Standalone command-line downloader for supported video sites. MPV also
# automatically uses it to play supported video-site URLs.
AddPackage yt-dlp

# An image viewing/manipulation program
AddPackage imagemagick

# Lightweight Wayland-native image viewer with a borderless, image-only mode.
AddPackage swayimg

# For sailing the high seas.
#
# (Includes a bin wrapper that adds a path override to prevent creating
# ~/.stremio-server in the home dir and follow XDG Base Dir instead.)
AddPackage --foreign stremio-linux-shell
CopyFile /usr/local/bin/stremio 755
CopyFile /usr/local/share/applications/com.stremio.Stremio.desktop

# Music streaming service
AddPackage --foreign spotify
