using FSH.Framework.Core.Context;
using FSH.Framework.Core.Exceptions;
using FSH.Framework.Shared.Multitenancy;
using FSH.Modules.Visitors.Contracts;

namespace FSH.Modules.Visitors.Services;

/// <summary>Who is calling: a visitor (visitors tenant) on their own data, or company staff on their company's visitors.</summary>
public sealed class VisitorsAccess(ICurrentUser currentUser)
{
    public static bool IsCompany(string? tenantId) =>
        !string.IsNullOrWhiteSpace(tenantId)
        && !string.Equals(tenantId, VisitorsConstants.TenantId, StringComparison.OrdinalIgnoreCase)
        && !string.Equals(tenantId, MultitenancyConstants.Root.Id, StringComparison.OrdinalIgnoreCase);

    /// <summary>The calling visitor's account id; 403 for staff accounts.</summary>
    public Guid RequireVisitorUserId()
    {
        if (!string.Equals(currentUser.GetTenant(), VisitorsConstants.TenantId, StringComparison.OrdinalIgnoreCase))
        {
            throw new ForbiddenException("This endpoint is for visitor accounts. Sign in with the visitors tenant.");
        }
        return currentUser.GetUserId();
    }

    public string? VisitorEmail() => currentUser.GetUserEmail();

    /// <summary>Tenant id of the calling staff member's company; 403 for visitor or platform accounts.</summary>
    public string RequireCompanyId()
    {
        string? tenant = currentUser.GetTenant();
        return IsCompany(tenant) ? tenant! : throw new ForbiddenException("This endpoint is for company staff.");
    }
}
