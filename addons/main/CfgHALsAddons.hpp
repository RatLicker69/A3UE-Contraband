class CfgHALsAddons {
    class cfgHALsStore {
        class categories {
            class ctb_substances {
                displayName = CSTRING(Narcotics);
                picture = QPATHTOF(data\ui\drug_packet_ca.paa);
                class ctb_Cannabis {price = 90; stock = UNLIMITED_STOCK;};
                class ctb_Hashish {price = 140; stock = UNLIMITED_STOCK;};
                class ctb_Khat {price = 75; stock = UNLIMITED_STOCK;};
                class ctb_Cocaine {price = 420; stock = UNLIMITED_STOCK;};
                class ctb_Amphetamines {price = 240; stock = UNLIMITED_STOCK;};
                class ctb_Methamphetamine {price = 360; stock = UNLIMITED_STOCK;};
                class ctb_BrownBrown {price = 110; stock = UNLIMITED_STOCK;};
                class ctb_CaffeineTablets {price = 35; stock = UNLIMITED_STOCK;};
                class ctb_Morphine {price = 300; stock = UNLIMITED_STOCK;};
                class ctb_Tramadol {price = 150; stock = UNLIMITED_STOCK;};
                class ctb_Heroin {price = 500; stock = UNLIMITED_STOCK;};
                class ctb_Opium {price = 280; stock = UNLIMITED_STOCK;};
            };
        };

        class stores {
            class ctb_stock {
                displayName = CSTRING(ArmsDealer);
                categories[] = {"ctb_substances"};
            };
        };
    };
};
