class CfgHALsAddons {
    class cfgHALsStore {
        class categories {
            class ctb_substances {
                displayName = CSTRING(Narcotics);
                picture = QPATHTOF(data\ui\drug_packet_ca.paa);
                class ctb_Cannabis {price = 90; stock = 12;};
                class ctb_Hashish {price = 140; stock = 10;};
                class ctb_Khat {price = 75; stock = 12;};
                class ctb_Cocaine {price = 420; stock = 8;};
                class ctb_Amphetamines {price = 240; stock = 10;};
                class ctb_Methamphetamine {price = 360; stock = 8;};
                class ctb_BrownBrown {price = 110; stock = 12;};
                class ctb_CaffeineTablets {price = 35; stock = 12;};
                class ctb_Morphine {price = 300; stock = 8;};
                class ctb_Tramadol {price = 150; stock = 10;};
                class ctb_Heroin {price = 500; stock = 8;};
                class ctb_Opium {price = 280; stock = 8;};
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
