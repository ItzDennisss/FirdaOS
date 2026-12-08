/*
   FirdaOS - Plasma setup script for the Application Launcher (Kickoff).

   Plasma runs this once, when a look-and-feel layout creates the launcher
   (first login of a new user, or when a Global Theme layout is applied).
   It replaces the default launcher icon with the FirdaOS "F"
   (/usr/share/icons/hicolor/*/apps/firdaos-launcher.png).
*/
applet.currentConfigGroup = ["General"];
applet.writeConfig("icon", "firdaos-launcher");
