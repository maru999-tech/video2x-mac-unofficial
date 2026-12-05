-- Video2X.app: starts the server on click and stops it on quit.
property launcherName : "video2x-app-launcher.sh"

on launcherPath()
	return POSIX path of (path to resource launcherName)
end launcherPath

on run
	do shell script quoted form of launcherPath() & " start"
end run

-- Keeps the application present in the Dock while it is in use.
on idle
	return 5
end idle

on quit
	try
		do shell script quoted form of launcherPath() & " stop"
	end try
	continue quit
end quit
