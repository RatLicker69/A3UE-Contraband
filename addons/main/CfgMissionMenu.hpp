// ponytail: A3UE v12.0.3 missionMenu has no public extension API. Replace when one exists; recheck if dialog inheritance/control names change
class SimpleMenuBig;
class missionMenu: SimpleMenuBig {
    // Preserve the inherited blur callback; this display doesn't call BIS_fnc_initDisplay/CBA XEH.
    onLoad = QUOTE(call compile getText (configFile >> 'SimpleMenuBig' >> 'onLoad'); call FUNC(missionMenu));
};
