# /etc/fish/conf.d/alias.fish
# Global alias configuration for Fish shell

# Guard: Only execute if the current shell session is interactive.
if status is-interactive

    # Relabel moved files for their destination (SELinux)
    alias mv='mv -Z'

    # Zed Preview (skipped inside the Flatpak, which has its own zed command)
    if type -q flatpak
        alias zed='flatpak run dev.zed.Zed-Preview'
    end
end
