#!/usr/bin/env bash
# Opens a NEW iTerm window running the given shell command (usage: _open.sh "<command>" [keep-shell])
CMD="unset HTTPS_PROXY https_proxy HTTP_PROXY http_proxy ALL_PROXY all_proxy NODE_EXTRA_CA_CERTS SSL_CERT_FILE REQUESTS_CA_BUNDLE; export NVM_BIN=\"\$(ls -d \$HOME/.nvm/versions/node/*/bin 2>/dev/null | tail -1)\"; export PATH=\"\$NVM_BIN:\$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:\$PATH\"; cd \"\$HOME/Documents/code/passport-demo\" && $1"
[ "${2:-0}" = 1 ] && CMD="$CMD; echo; echo '[done]'; exec \"\$SHELL\" -l"
osascript - "$CMD" <<'OSA'
on run argv
  tell application "iTerm"
    activate
    set c to "/bin/bash -lc " & quoted form of (item 1 of argv)
    try
      create window with profile "Demo" command c
    on error
      create window with default profile command c
    end try
  end tell
end run
OSA
