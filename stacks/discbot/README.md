# discbot

A self-hosted Discord music bot that streams audio from YouTube into voice channels.

**Stack:** Python 3.12 · discord.py (voice) · yt-dlp · FFmpeg · Docker

## Features

- `/play <url or search>` with a per-server queue, plus `skip`, `pause`, `resume`, `queue`, `stop`, `join` and `leave`
- Slash commands and `!` prefix commands from one definition (`hybrid_command`)
- Leaves on its own after 5 minutes of silence or 60 seconds alone in a channel
- Checks permissions before joining, so a missing permission gives a clear message instead of a silent 30-second timeout
- FFmpeg reconnect flags keep long streams playing when YouTube drops the connection

## Engineering notes

- yt-dlp is blocking, so lookups run in a thread pool (`run_in_executor`) to keep the event loop responsive.
- The voice player's `after` callback fires on another thread; the next track is scheduled back onto the
  bot's loop with `call_soon_threadsafe`.
- The image is `python:3.12-slim` with only `ffmpeg` and `libopus0` added, and the apt lists are cleaned up.
- The container is capped at 256 MB of RAM and half a CPU, with rotated logs, so it can't starve Jellyfin's transcoder.

## Run

```bash
cp .env.example .env   # add your bot token
docker compose up -d --build
```
