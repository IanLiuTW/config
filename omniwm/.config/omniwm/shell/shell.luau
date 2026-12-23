return {
    profile = "default",
    profiles = {
        default = {
            center = {
                "media",
            },
            hiddenBar = {
                enabled = true,
            },
            leading = {
                "apple-menu",
                "app-menu",
                "stats",
                "workspaces",
            },
            priority = {
                "workspaces",
                "clock",
                "apple-menu",
                "app-menu",
                "control-center",
                "battery-details",
                "wifi",
                "volume",
                "menu-extras",
                "media",
                "stats",
            },
            theme = "tokyo-night",
            trailing = {
                "menu-extras",
                "volume",
                "wifi",
                "control-center",
                "battery-details",
                "clock",
            },
            widgets = {
                clock = {
                    date = true,
                    icon = false,
                    interval = 1,
                },
                ["menu-extras"] = {
                    order = {
                        "hotspot",
                        "windows app",
                        "remote desktop",
                        "tunnelblick",
                        "slack",
                        "teams",
                        "outlook",
                    },
                },
                stats = {
                    variant = "graph",
                },
                workspaces = {
                    compact = false,
                    indicator = "underline",
                    occupiedBackground = false,
                },
            },
            workspaceBar = {
                autoHide = false,
                backgroundOpacity = 1.0,
                height = 34.0,
                hideEmptyWorkspaces = true,
                notificationBadges = "text",
                reserveLayoutSpace = false,
                showItemBackgrounds = false,
                solidBlackBackground = false,
                transparentBackground = false,
                yOffset = 0.0,
            },
        },
    },
}
