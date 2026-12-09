using FSH.Framework.Shared.Constants;

namespace FSH.Modules.Visitors.Contracts.Authorization;

/// <summary>
/// Company staff: the visitors who took a ticket or an appointment with the company. Not basic:
/// personal data. The desk sees name and phone of a ticket's owner with the desk permissions.
/// </summary>
public static class VisitorsPermissions
{
    public static class Visitors
    {
        public const string Resource = "Visitors.Visitors";
        public const string View = $"Permissions.{Resource}.View";
    }

    public static IReadOnlyList<FshPermission> All { get; } =
    [
        new("View Visitors", ActionConstants.View, Visitors.Resource),
    ];
}
