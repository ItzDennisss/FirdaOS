/*
   FirdaOS - Plasma update script: switch EXISTING profiles to the FirdaOS "F"
   launcher icon, once. Plasma runs update scripts one time per profile.

   Only a stock icon is replaced; a launcher icon the user picked themselves
   is left alone.
*/
var stockIcons = [
    "start-here",
    "start-here-symbolic",
    "start-here-kde",
    "start-here-kde-symbolic",
    "start-here-kde-plasma",
    "start-here-kde-plasma-symbolic",
    "start-here-kde-fedora"
];

var launcherTypes = [
    "org.kde.plasma.kickoff",
    "org.kde.plasma.kicker",
    "org.kde.plasma.kickerdash"
];

for (var i = 0; i < panelIds.length; ++i) {
    var panel = panelById(panelIds[i]);
    if (!panel) continue;
    var ids = panel.widgetIds;
    for (var j = 0; j < ids.length; ++j) {
        var widget = panel.widgetById(ids[j]);
        if (!widget || launcherTypes.indexOf(widget.type) < 0) continue;
        widget.currentConfigGroup = ["General"];
        var current = widget.readConfig("icon", "start-here-kde-symbolic");
        if (stockIcons.indexOf(current) >= 0) {
            widget.writeConfig("icon", "firdaos-launcher");
        }
    }
}
