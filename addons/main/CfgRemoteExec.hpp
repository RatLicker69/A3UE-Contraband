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
            allowedTargets = REMOTE_TARGET_CLIENT;
            jip = 0;
        };
    };
};
