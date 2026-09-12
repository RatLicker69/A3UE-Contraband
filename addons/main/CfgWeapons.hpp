class CfgWeapons {
    class ItemCore;
    class InventoryItem_Base_F;

    class ctb_ItemBase: ItemCore {
        scope = 1;
        author = MOD_AUTHOR;
        // Same inert inventory pattern as Antistasi's self-revive kit.
        simulation = "ItemMineDetector";
        detectRange = -1;

        class ItemInfo: InventoryItem_Base_F {
            mass = 2;
        };
    };

    class ctb_Cannabis: ctb_ItemBase {
        scope = 2;
        displayName = CSTRING(Cannabis);
        descriptionShort = CSTRING(CannabisDescription);
        picture = QPATHTOF(data\ui\drug_leaf_ca.paa);
        model = "\A3\Weapons_F\Items\FirstAidkit";
    };

    class ctb_Hashish: ctb_ItemBase {
        scope = 2;
        displayName = CSTRING(Hashish);
        descriptionShort = CSTRING(HashishDescription);
        picture = QPATHTOF(data\ui\drug_leaf_ca.paa);
        model = "\A3\Weapons_F\Items\FirstAidkit";
    };

    class ctb_Khat: ctb_ItemBase {
        scope = 2;
        displayName = CSTRING(Khat);
        descriptionShort = CSTRING(KhatDescription);
        picture = QPATHTOF(data\ui\drug_leaf_ca.paa);
        model = "\A3\Weapons_F\Items\FirstAidkit";
    };

    class ctb_Cocaine: ctb_ItemBase {
        scope = 2;
        displayName = CSTRING(Cocaine);
        descriptionShort = CSTRING(CocaineDescription);
        picture = QPATHTOF(data\ui\drug_packet_ca.paa);
        model = "\A3\Weapons_F\Items\FirstAidkit";
    };

    class ctb_Amphetamines: ctb_ItemBase {
        scope = 2;
        displayName = CSTRING(Amphetamines);
        descriptionShort = CSTRING(AmphetaminesDescription);
        picture = QPATHTOF(data\ui\drug_pills_ca.paa);
        model = "\A3\Weapons_F\Items\Medikit";
    };

    class ctb_Methamphetamine: ctb_ItemBase {
        scope = 2;
        displayName = CSTRING(Methamphetamine);
        descriptionShort = CSTRING(MethamphetamineDescription);
        picture = QPATHTOF(data\ui\drug_packet_ca.paa);
        model = "\A3\Weapons_F\Items\FirstAidkit";
    };

    class ctb_BrownBrown: ctb_ItemBase {
        scope = 2;
        displayName = CSTRING(BrownBrown);
        descriptionShort = CSTRING(BrownBrownDescription);
        picture = QPATHTOF(data\ui\drug_packet_ca.paa);
        model = "\A3\Weapons_F\Items\FirstAidkit";
    };

    class ctb_CaffeineTablets: ctb_ItemBase {
        scope = 2;
        displayName = CSTRING(CaffeineTablets);
        descriptionShort = CSTRING(CaffeineTabletsDescription);
        picture = QPATHTOF(data\ui\drug_pills_ca.paa);
        model = "\A3\Weapons_F\Items\Medikit";
    };

    class ctb_Morphine: ctb_ItemBase {
        scope = 2;
        displayName = CSTRING(Morphine);
        descriptionShort = CSTRING(MorphineDescription);
        picture = QPATHTOF(data\ui\drug_medical_ca.paa);
        model = "\A3\Weapons_F\Items\Medikit";
    };

    class ctb_Tramadol: ctb_ItemBase {
        scope = 2;
        displayName = CSTRING(Tramadol);
        descriptionShort = CSTRING(TramadolDescription);
        picture = QPATHTOF(data\ui\drug_pills_ca.paa);
        model = "\A3\Weapons_F\Items\Medikit";
    };

    class ctb_Heroin: ctb_ItemBase {
        scope = 2;
        displayName = CSTRING(Heroin);
        descriptionShort = CSTRING(HeroinDescription);
        picture = QPATHTOF(data\ui\drug_packet_ca.paa);
        model = "\A3\Weapons_F\Items\FirstAidkit";
    };

    class ctb_Opium: ctb_ItemBase {
        scope = 2;
        displayName = CSTRING(Opium);
        descriptionShort = CSTRING(OpiumDescription);
        picture = QPATHTOF(data\ui\drug_leaf_ca.paa);
        model = "\A3\Weapons_F\Items\FirstAidkit";
    };
};
