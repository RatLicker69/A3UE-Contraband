class A3U {
    class forbiddenItems {
        class forbidden_limited_base;
        class ctb_Cannabis: forbidden_limited_base {};
        class ctb_Hashish: forbidden_limited_base {};
        class ctb_Khat: forbidden_limited_base {};
        class ctb_Cocaine: forbidden_limited_base {};
        class ctb_Amphetamines: forbidden_limited_base {};
        class ctb_Methamphetamine: forbidden_limited_base {};
        class ctb_BrownBrown: forbidden_limited_base {};
        class ctb_CaffeineTablets: forbidden_limited_base {};
        class ctb_Morphine: forbidden_limited_base {};
        class ctb_Tramadol: forbidden_limited_base {};
        class ctb_Heroin: forbidden_limited_base {};
        class ctb_Opium: forbidden_limited_base {};
    };

    class traderAddons {
        class addons_ctb {
            addons[] = {QUOTE(ADDON)};
            weapons = "weapons_ctb";
        };

        class traderWeapons {
            class weapons_ctb {
                prefix = "ctb_stock";
            };
        };
    };
};
