class CfgContraband {
    order[] = {
        "cannabis",
        "khat",
        "caffeine_tablets",
        "brown_brown",
        "hashish",
        "tramadol",
        "amphetamines",
        "cocaine",
        "morphine",
        "opium",
        "methamphetamine",
        "heroin"
    };

    class Tiers {
        class small {
            name = CSTRING(TierSmall);
            repReward = 2;
            repPenalty = 1;
        };

        class standard {
            name = CSTRING(TierStandard);
            repReward = 4;
            repPenalty = 2;
        };

        class large {
            name = CSTRING(TierLarge);
            repReward = 7;
            repPenalty = 3;
        };
    };

    class Heat {
        maximum = 100;
        successSmall = 3;
        successStandard = 5;
        successLarge = 8;
        failureSmall = 8;
        failureStandard = 12;
        failureLarge = 18;
        supplierLostBonus = 4;
        buyerLostBonus = 5;
        cargoLostBonus = 3;
        decayAmount = 1;
        decayInterval = 720;
        maximumRoutePressure = 25;
        maximumRoutePremium = 0.20;
        maximumHeatPremium = 0.20;
    };

    class Effects {
        class calm {
            aimCoef = 0.72;
            animSpeedCoef = 0.96;
            staminaTick = -1;
            tick = 5;
        };

        class endurance {
            aimCoef = 0.92;
            animSpeedCoef = 1;
            staminaTick = 7;
            tick = 4;
        };

        class stimulant_short {
            aimCoef = 0.65;
            animSpeedCoef = 1.05;
            staminaTick = 12;
            tick = 3;
        };

        class stimulant_long {
            aimCoef = 0.72;
            animSpeedCoef = 1.03;
            staminaTick = 9;
            tick = 4;
        };

        class painkiller_light {
            aimCoef = 0.82;
            animSpeedCoef = 0.96;
            staminaTick = -2;
            tick = 5;
        };

        class painkiller_heavy {
            aimCoef = 0.7;
            animSpeedCoef = 0.86;
            staminaTick = -4;
            tick = 4;
        };

        class brown_brown {
            aimCoef = 0.58;
            animSpeedCoef = 1.07;
            staminaTick = 14;
            tick = 3;
        };
    };

    // Economy/gameplay values live here. CfgWeapons only mirrors engine-required item presentation metadata.
    // Smuggling targets roughly 45/50/55% expected gross profit for small/standard/large routes.
    class Commodities {
        class cannabis {
            displayName = CSTRING(Cannabis);
            useMessage = CSTRING(CannabisUseMessage);
            crashMessage = CSTRING(CannabisCrashMessage);
            itemClass = "ctb_Cannabis";
            personalPrice = 90;
            factionPackQuantity = 10;
            factionPackPrice = 700;
            smugglingBuyPrice = 1800;
            smugglingSellMin = 2450;
            smugglingSellMax = 2800;
            reputationRequired = 0;
            shipmentTier = "small";
            effectProfile = "calm";
            effectDuration = 480;
            crashDuration = 60;
            crashStaminaTick = -2;
            adverseChance = 0;
        };

        class hashish {
            displayName = CSTRING(Hashish);
            useMessage = CSTRING(HashishUseMessage);
            crashMessage = CSTRING(HashishCrashMessage);
            itemClass = "ctb_Hashish";
            personalPrice = 140;
            factionPackQuantity = 10;
            factionPackPrice = 1050;
            smugglingBuyPrice = 4200;
            smugglingSellMin = 5900;
            smugglingSellMax = 6700;
            reputationRequired = 20;
            shipmentTier = "standard";
            effectProfile = "calm";
            effectDuration = 600;
            crashDuration = 75;
            crashStaminaTick = -3;
            adverseChance = 0;
        };

        class khat {
            displayName = CSTRING(Khat);
            useMessage = CSTRING(KhatUseMessage);
            crashMessage = CSTRING(KhatCrashMessage);
            itemClass = "ctb_Khat";
            personalPrice = 75;
            factionPackQuantity = 10;
            factionPackPrice = 550;
            smugglingBuyPrice = 1600;
            smugglingSellMin = 2200;
            smugglingSellMax = 2500;
            reputationRequired = 0;
            shipmentTier = "small";
            effectProfile = "endurance";
            effectDuration = 480;
            crashDuration = 90;
            crashStaminaTick = -4;
            adverseChance = 0;
        };

        class cocaine {
            displayName = CSTRING(Cocaine);
            useMessage = CSTRING(CocaineUseMessage);
            crashMessage = CSTRING(CocaineCrashMessage);
            itemClass = "ctb_Cocaine";
            personalPrice = 420;
            factionPackQuantity = 8;
            factionPackPrice = 2700;
            smugglingBuyPrice = 9000;
            smugglingSellMin = 13100;
            smugglingSellMax = 14900;
            reputationRequired = 40;
            shipmentTier = "large";
            effectProfile = "stimulant_short";
            effectDuration = 360;
            crashDuration = 90;
            crashStaminaTick = -9;
            adverseChance = 0.08;
        };

        class amphetamines {
            displayName = CSTRING(Amphetamines);
            useMessage = CSTRING(AmphetaminesUseMessage);
            crashMessage = CSTRING(AmphetaminesCrashMessage);
            itemClass = "ctb_Amphetamines";
            personalPrice = 240;
            factionPackQuantity = 10;
            factionPackPrice = 1800;
            smugglingBuyPrice = 5200;
            smugglingSellMin = 7300;
            smugglingSellMax = 8300;
            reputationRequired = 30;
            shipmentTier = "standard";
            effectProfile = "stimulant_long";
            effectDuration = 720;
            crashDuration = 120;
            crashStaminaTick = -7;
            adverseChance = 0.05;
        };

        class methamphetamine {
            displayName = CSTRING(Methamphetamine);
            useMessage = CSTRING(MethamphetamineUseMessage);
            crashMessage = CSTRING(MethamphetamineCrashMessage);
            itemClass = "ctb_Methamphetamine";
            personalPrice = 360;
            factionPackQuantity = 8;
            factionPackPrice = 2300;
            smugglingBuyPrice = 7600;
            smugglingSellMin = 11100;
            smugglingSellMax = 12500;
            reputationRequired = 55;
            shipmentTier = "large";
            effectProfile = "stimulant_long";
            effectDuration = 900;
            crashDuration = 180;
            crashStaminaTick = -10;
            adverseChance = 0.2;
        };

        class brown_brown {
            displayName = CSTRING(BrownBrown);
            useMessage = CSTRING(BrownBrownUseMessage);
            crashMessage = CSTRING(BrownBrownCrashMessage);
            itemClass = "ctb_BrownBrown";
            personalPrice = 110;
            factionPackQuantity = 10;
            factionPackPrice = 800;
            smugglingBuyPrice = 2200;
            smugglingSellMin = 3000;
            smugglingSellMax = 3400;
            reputationRequired = 10;
            shipmentTier = "small";
            effectProfile = "brown_brown";
            effectDuration = 300;
            crashDuration = 120;
            crashStaminaTick = -12;
            adverseChance = 0.3;
        };

        class caffeine_tablets {
            displayName = CSTRING(CaffeineTablets);
            useMessage = CSTRING(CaffeineTabletsUseMessage);
            itemClass = "ctb_CaffeineTablets";
            personalPrice = 35;
            factionPackQuantity = 12;
            factionPackPrice = 300;
            smugglingBuyPrice = 1200;
            smugglingSellMin = 1650;
            smugglingSellMax = 1850;
            reputationRequired = 0;
            shipmentTier = "small";
            effectProfile = "endurance";
            effectDuration = 360;
            crashDuration = 0;
            crashStaminaTick = 0;
            adverseChance = 0;
        };

        class morphine {
            displayName = CSTRING(Morphine);
            useMessage = CSTRING(MorphineUseMessage);
            crashMessage = CSTRING(MorphineCrashMessage);
            itemClass = "ctb_Morphine";
            personalPrice = 300;
            acePainSuppress = 0.60;
            factionPackQuantity = 8;
            factionPackPrice = 1900;
            smugglingBuyPrice = 7000;
            smugglingSellMin = 10200;
            smugglingSellMax = 11600;
            reputationRequired = 40;
            shipmentTier = "large";
            effectProfile = "painkiller_heavy";
            effectDuration = 720;
            crashDuration = 90;
            crashStaminaTick = -4;
            adverseChance = 0.04;
        };

        class tramadol {
            displayName = CSTRING(Tramadol);
            useMessage = CSTRING(TramadolUseMessage);
            crashMessage = CSTRING(TramadolCrashMessage);
            itemClass = "ctb_Tramadol";
            personalPrice = 150;
            acePainSuppress = 0.35;
            factionPackQuantity = 10;
            factionPackPrice = 1100;
            smugglingBuyPrice = 4400;
            smugglingSellMin = 6200;
            smugglingSellMax = 7000;
            reputationRequired = 20;
            shipmentTier = "standard";
            effectProfile = "painkiller_light";
            effectDuration = 600;
            crashDuration = 60;
            crashStaminaTick = -2;
            adverseChance = 0.02;
        };

        class heroin {
            displayName = CSTRING(Heroin);
            useMessage = CSTRING(HeroinUseMessage);
            crashMessage = CSTRING(HeroinCrashMessage);
            itemClass = "ctb_Heroin";
            personalPrice = 500;
            acePainSuppress = 0.80;
            factionPackQuantity = 6;
            factionPackPrice = 2400;
            smugglingBuyPrice = 9800;
            smugglingSellMin = 14300;
            smugglingSellMax = 16200;
            reputationRequired = 60;
            shipmentTier = "large";
            effectProfile = "painkiller_heavy";
            effectDuration = 720;
            crashDuration = 150;
            crashStaminaTick = -8;
            adverseChance = 0.15;
        };

        class opium {
            displayName = CSTRING(Opium);
            useMessage = CSTRING(OpiumUseMessage);
            crashMessage = CSTRING(OpiumCrashMessage);
            itemClass = "ctb_Opium";
            personalPrice = 280;
            acePainSuppress = 0.65;
            factionPackQuantity = 8;
            factionPackPrice = 1700;
            smugglingBuyPrice = 7200;
            smugglingSellMin = 10500;
            smugglingSellMax = 11900;
            reputationRequired = 50;
            shipmentTier = "large";
            effectProfile = "painkiller_heavy";
            effectDuration = 900;
            crashDuration = 120;
            crashStaminaTick = -5;
            adverseChance = 0.08;
        };
    };
};
