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
            deadline = 2700;
        };

        class standard {
            name = CSTRING(TierStandard);
            repReward = 4;
            repPenalty = 2;
            deadline = 3600;
        };

        class large {
            name = CSTRING(TierLarge);
            repReward = 7;
            repPenalty = 3;
            deadline = 5400;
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
        decayInterval = 90;
        maximumRoutePressure = 25;
        maximumRoutePremium = 0.20;
        maximumHeatPremium = 0.08;
    };

    class Offers {
        modifierOrder[] = {"routine", "urgent", "fragile", "hot", "quiet"};
        lifetime = 900;
        minimumBoardSize = 1;
        baseBoardSize = 3;
        maximumBoardSize = 5;
        maximumReputationBoardBonus = 2;
        maximumHeatBoardPenalty = 2;
        maximumReputationPremium = 0.10;
    };

    class Market {
        minimum = 80;
        neutral = 100;
        maximum = 120;
        maximumPayoutAdjustment = 0.12;
        successChange = 6;
        failureChange = 2;
        recoveryAmount = 1;
        recoveryInterval = 600;
        bandThreshold = 5;
    };

    class NetworkStock {
        syncInterval = 2;
        lowThreshold = 0.25;
        wellStockedThreshold = 0.75;
    };

    class Network {
        progressThresholds[] = {1, 4, 8};
        establishedOriginPreference = 3;
        entrenchedOriginPreference = 6;
        establishedInvestmentDiscount = 0.03;
        entrenchedInvestmentDiscount = 0.05;
        establishedStockBonus = 2;
        entrenchedStockBonus = 4;
        exposedBenefitMultiplier = 0.5;
        exposedEndpointRisk = 4;
        genericChannelBenefitMultiplier = 0.5;
        matchingChannelPreference = 5;
    };

    class Channels {
        class local {
            name = CSTRING(ChannelLocal);
            preferredCategories[] = {"city", "resource"};
            preferredWeights[] = {5, 3};
            fallbackCategories[] = {"control", "outpost", "factory"};
            fallbackWeight = 0.35;
        };

        class diverted {
            name = CSTRING(ChannelDiverted);
            preferredCategories[] = {"city", "factory", "control", "administration"};
            preferredWeights[] = {4, 5, 3, 3};
            fallbackCategories[] = {"resource", "outpost", "milbase"};
            fallbackWeight = 0.3;
        };

        class synthetic {
            name = CSTRING(ChannelSynthetic);
            preferredCategories[] = {"factory", "resource", "city"};
            preferredWeights[] = {6, 4, 2};
            fallbackCategories[] = {"control", "outpost", "milbase"};
            fallbackWeight = 0.25;
        };

        class imported {
            name = CSTRING(ChannelImported);
            preferredCategories[] = {"seaport", "airport"};
            preferredWeights[] = {6, 5};
            fallbackCategories[] = {"milbase", "outpost"};
            fallbackWeight = 0.2;
        };
    };

    class Archetypes {
        class direct {
            name = CSTRING(ArchetypeDirect);
            smallWeight = 70;
            standardWeight = 55;
            largeWeight = 45;
            minimumReputation = 0;
            crateMinimum = 1;
            crateMaximum = 1;
            investmentMultiplier = 1;
            payoutMultiplier = 1;
            stockMultiplier = 1;
            heatMultiplier = 1;
            exposureMultiplier = 1;
            deadlineMultiplier = 1;
            riskBonus = 0;
            preferredProfiles[] = {};
        };

        class bulk {
            name = CSTRING(ArchetypeBulk);
            smallWeight = 0;
            standardWeight = 18;
            largeWeight = 35;
            minimumReputation = 25;
            crateMinimum = 2;
            crateMaximum = 3;
            investmentMultiplier = 1.45;
            payoutMultiplier = 1.55;
            stockMultiplier = 1.6;
            heatMultiplier = 1.25;
            exposureMultiplier = 1.35;
            deadlineMultiplier = 1.15;
            riskBonus = 6;
            additionalCrateScale = 0.12;
            preferredProfiles[] = {"diverted", "synthetic", "imported"};
        };

        class dead_drop {
            name = CSTRING(ArchetypeDeadDrop);
            smallWeight = 30;
            standardWeight = 16;
            largeWeight = 0;
            minimumReputation = 10;
            crateMinimum = 1;
            crateMaximum = 1;
            investmentMultiplier = 0.95;
            payoutMultiplier = 0.96;
            stockMultiplier = 0.9;
            heatMultiplier = 0.75;
            exposureMultiplier = 0.8;
            deadlineMultiplier = 0.95;
            riskBonus = 0;
            preferredProfiles[] = {"local"};
        };

        class relay {
            name = CSTRING(ArchetypeRelay);
            smallWeight = 0;
            standardWeight = 16;
            largeWeight = 25;
            minimumReputation = 30;
            crateMinimum = 1;
            crateMaximum = 1;
            investmentMultiplier = 1.15;
            payoutMultiplier = 1.22;
            stockMultiplier = 1.2;
            heatMultiplier = 1.1;
            exposureMultiplier = 1.1;
            deadlineMultiplier = 1.2;
            riskBonus = 0;
            preferredProfiles[] = {"imported", "synthetic"};
            minimumRelayLevel = 2;
            maximumDetourMultiplier = 1.6;
        };
    };

    class MajorDeals {
        minimumReputation = 75;
        minimumSupplierLevel = 2;
        chance = 0.08;
        investmentMultiplier = 1.25;
        payoutMultiplier = 1.3;
        stockMultiplier = 1.35;
        heatMultiplier = 1.25;
        exposureMultiplier = 1.25;
        reputationMultiplier = 1.5;
    };

    class RouteExposure {
        maximum = 100;
        successIncrease = 4;
        failureIncrease = 12;
        severeFailureBonus = 4;
        decayInterval = 1800;
        decayAmount = 2;
        maximumRiskPressure = 20;
        maximumPayoutContribution = 0.08;
    };

    class Incidents {
        minimumHeat = 60;
        checkInterval = 600;
        cooldown = 3600;
        chance = 0.15;
        deadline = 1800;
        minimumProgress = 4;
        stockLoss = 3;
        stockRecovery = 2;
        heatSuccessReduction = 8;
        heatFailureIncrease = 3;
    };

    class Modifiers {
        class routine {
            name = CSTRING(ModifierRoutine);
            smallWeight = 50;
            standardWeight = 35;
            largeWeight = 20;
            reputationWeight = -10;
            heatWeight = -5;
            payoutMultiplier = 1;
            heatMultiplier = 1;
            deadlineMultiplier = 1;
            routeBias = 0;
            fragileDamage = 1;
        };

        class urgent {
            name = CSTRING(ModifierUrgent);
            smallWeight = 30;
            standardWeight = 25;
            largeWeight = 15;
            reputationWeight = 5;
            heatWeight = 0;
            payoutMultiplier = 1.15;
            heatMultiplier = 1.1;
            deadlineMultiplier = 0.55;
            routeBias = 0;
            fragileDamage = 1;
        };

        class fragile {
            name = CSTRING(ModifierFragile);
            smallWeight = 5;
            standardWeight = 20;
            largeWeight = 30;
            reputationWeight = 10;
            heatWeight = 0;
            payoutMultiplier = 1.18;
            heatMultiplier = 1;
            deadlineMultiplier = 1;
            routeBias = 0;
            fragileDamage = 0.15;
        };

        class hot {
            name = CSTRING(ModifierHot);
            smallWeight = 5;
            standardWeight = 15;
            largeWeight = 30;
            reputationWeight = 10;
            heatWeight = 25;
            payoutMultiplier = 1.22;
            heatMultiplier = 1.5;
            deadlineMultiplier = 1;
            routeBias = 0.2;
            fragileDamage = 1;
        };

        class quiet {
            name = CSTRING(ModifierQuiet);
            smallWeight = 25;
            standardWeight = 15;
            largeWeight = 5;
            reputationWeight = 5;
            heatWeight = -10;
            payoutMultiplier = 0.92;
            heatMultiplier = 0.65;
            deadlineMultiplier = 1;
            routeBias = -0.2;
            fragileDamage = 1;
        };
    };

    class Effects {
        class calm {
            aimCoef = 0.72;
            animSpeedCoef = 0.96;
            staminaTick = -1;
            tick = 5;
        };

        class endurance {
            aimCoef = 0.95;
            animSpeedCoef = 1;
            staminaTick = 2;
            tick = 5;
        };

        class stimulant_short {
            aimCoef = 0.78;
            animSpeedCoef = 1.03;
            staminaTick = 4;
            tick = 4;
        };

        class stimulant_long {
            aimCoef = 0.84;
            animSpeedCoef = 1.02;
            staminaTick = 3;
            tick = 5;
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
            aimCoef = 0.72;
            animSpeedCoef = 1.04;
            staminaTick = 5;
            tick = 4;
        };
    };

    // Economy/gameplay values live here. CfgWeapons only mirrors engine-required item presentation metadata.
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
            sourceProfile = "local";
            networkStockMax = 30;
            networkStockStart = 12;
            networkStockReplenish = 12;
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
            sourceProfile = "local";
            networkStockMax = 24;
            networkStockStart = 10;
            networkStockReplenish = 10;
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
            sourceProfile = "local";
            networkStockMax = 30;
            networkStockStart = 12;
            networkStockReplenish = 12;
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
            sourceProfile = "imported";
            networkStockMax = 18;
            networkStockStart = 8;
            networkStockReplenish = 8;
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
            sourceProfile = "synthetic";
            networkStockMax = 24;
            networkStockStart = 10;
            networkStockReplenish = 10;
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
            sourceProfile = "synthetic";
            networkStockMax = 18;
            networkStockStart = 8;
            networkStockReplenish = 8;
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
            sourceProfile = "local";
            networkStockMax = 30;
            networkStockStart = 12;
            networkStockReplenish = 12;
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
            sourceProfile = "diverted";
            networkStockMax = 30;
            networkStockStart = 12;
            networkStockReplenish = 12;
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
            sourceProfile = "diverted";
            networkStockMax = 18;
            networkStockStart = 8;
            networkStockReplenish = 8;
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
            sourceProfile = "diverted";
            networkStockMax = 24;
            networkStockStart = 10;
            networkStockReplenish = 10;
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
            sourceProfile = "imported";
            networkStockMax = 18;
            networkStockStart = 8;
            networkStockReplenish = 8;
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
            sourceProfile = "local";
            networkStockMax = 18;
            networkStockStart = 8;
            networkStockReplenish = 8;
            effectProfile = "painkiller_heavy";
            effectDuration = 900;
            crashDuration = 120;
            crashStaminaTick = -5;
            adverseChance = 0.08;
        };
    };
};
