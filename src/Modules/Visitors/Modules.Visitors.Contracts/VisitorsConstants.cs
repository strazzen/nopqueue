namespace FSH.Modules.Visitors.Contracts;

/// <summary>
/// NopQueue identity model: every person who uses the queues has ONE account, in the shared
/// <see cref="TenantId"/> tenant, whatever company they visit. Companies are the other tenants
/// (except root). A company sees a visitor's data from the first ticket or appointment the visitor
/// takes with it.
/// </summary>
public static class VisitorsConstants
{
    /// <summary>Tenant that holds every visitor account. The visitors app signs in with this tenant.</summary>
    public const string TenantId = "visitors";

    public const string TenantName = "NopQueue Utenti";

    /// <summary>Role of every visitor account: no permissions (the app only calls the /me endpoints).</summary>
    public const string VisitorRole = "Visitor";

    /// <summary>Who a deleted visitor becomes in the records that stay (statistics, appointments).</summary>
    public const string DeletedVisitorName = "Utente eliminato";
}
