using FSH.Framework.Shared.Constants;

namespace FSH.Modules.Queues.Contracts.Authorization;

/// <summary>
/// Company-staff permissions. Visitor endpoints (/queues/me) need no permission: they require a
/// signed-in account of the visitors tenant. Paired devices (boards, kiosks) use their own token.
/// </summary>
public static class QueuesPermissions
{
    public const string ManageAction = "Manage";
    public const string OperateAction = "Operate";

    /// <summary>Sites, services, opening hours, counters and queue rules.</summary>
    public static class Setup
    {
        public const string Resource = "Queues.Setup";
        public const string View = $"Permissions.{Resource}.View";
        public const string Manage = $"Permissions.{Resource}.{ManageAction}";
    }

    /// <summary>The desk: open a counter, call, recall, serve, transfer, issue tickets.</summary>
    public static class Desk
    {
        public const string Resource = "Queues.Desk";
        public const string View = $"Permissions.{Resource}.View";
        public const string Operate = $"Permissions.{Resource}.{OperateAction}";
    }

    /// <summary>Waiting-room boards (Android TV) and kiosks: pair, configure, revoke.</summary>
    public static class Devices
    {
        public const string Resource = "Queues.Devices";
        public const string View = $"Permissions.{Resource}.View";
        public const string Manage = $"Permissions.{Resource}.{ManageAction}";
    }

    /// <summary>Appointments of the day, booking and cancelling for visitors and guests.</summary>
    public static class Appointments
    {
        public const string Resource = "Queues.Appointments";
        public const string View = $"Permissions.{Resource}.View";
        public const string Manage = $"Permissions.{Resource}.{ManageAction}";
    }

    /// <summary>Waiting times, served, no-shows, hourly load.</summary>
    public static class Stats
    {
        public const string Resource = "Queues.Stats";
        public const string View = $"Permissions.{Resource}.View";
    }

    public static IReadOnlyList<FshPermission> All { get; } =
    [
        new("View Queue Setup", ActionConstants.View, Setup.Resource, IsBasic: true),
        new("Manage Queue Setup", ManageAction, Setup.Resource),

        new("View Desk", ActionConstants.View, Desk.Resource, IsBasic: true),
        new("Operate Desk", OperateAction, Desk.Resource),

        new("View Queue Devices", ActionConstants.View, Devices.Resource, IsBasic: true),
        new("Manage Queue Devices", ManageAction, Devices.Resource),

        new("View Appointments", ActionConstants.View, Appointments.Resource, IsBasic: true),
        new("Manage Appointments", ManageAction, Appointments.Resource),

        new("View Queue Stats", ActionConstants.View, Stats.Resource),
    ];
}
