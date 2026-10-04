class CfgRemoteExec {
    class Functions {
        class FUNC(request) {
            allowedTargets = REMOTE_TARGET_SERVER;
            jip = 0;
        };

        class FUNC(actions) {
            allowedTargets = REMOTE_TARGET_ANY;
            jip = 1;
        };

        class FUNC(useDrug) {
            // Listen-server players own units on owner 2; hasInterface and sender checks gate effects.
            allowedTargets = REMOTE_TARGET_ANY;
            jip = 0;
        };
    };
};
