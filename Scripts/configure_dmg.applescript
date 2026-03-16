-- configure_dmg.applescript
-- Opens a staging FOLDER in Finder to bake icon positions into .DS_Store
-- before the DMG is created from that folder.
-- Usage: osascript Scripts/configure_dmg.applescript "/abs/path/to/staging" "AppName.app"
on run argv
    set stagingPath to item 1 of argv
    set appName to item 2 of argv

    tell application "Finder"
        set f to POSIX file stagingPath as alias
        open f
        delay 2
        tell front window
            set current view to icon view
            set toolbar visible to false
            set statusbar visible to false
            set bounds to {200, 120, 660, 380}
            delay 1
            set position of item appName to {140, 170}
            try
                set position of item "Applications" to {380, 170}
            end try
        end tell
        update f without registering applications
        delay 1
        close front window
    end tell
end run
