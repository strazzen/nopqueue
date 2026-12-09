using FSH.Framework.Core.Context;
using FSH.Framework.Core.Exceptions;
using FSH.Framework.Shared.Multitenancy;
using FSH.Modules.Visitors.Contracts;

namespace FSH.Modules.Queues.Services;

/// <summary>
/// Who is calling: the staff of a company (its tenant) or a visitor (account of the shared visitors
/// tenant). Queue data is global, so every handler resolves its scope here and filters by it.
/// </summary>
public sealed class QueuesAccess(ICurrentUser currentUser)
{
    public Guid UserId => currentUser.GetUserId();

    /// <summary>Tenant id of the calling staff member's company; 403 for visitor or platform accounts.</summary>
    public string RequireCompanyId()
    {
        string? tenant = currentUser.GetTenant();
        if (string.IsNullOrWhiteSpace(tenant)
            || string.Equals(tenant, VisitorsConstants.TenantId, StringComparison.OrdinalIgnoreCase)
            || string.Equals(tenant, MultitenancyConstants.Root.Id, StringComparison.OrdinalIgnoreCase))
        {
            throw new ForbiddenException("This endpoint is for company staff.");
        }
        return tenant;
    }

    /// <summary>The calling visitor's user id; 403 for staff accounts.</summary>
    public Guid RequireVisitorUserId()
    {
        if (!string.Equals(currentUser.GetTenant(), VisitorsConstants.TenantId, StringComparison.OrdinalIgnoreCase))
        {
            throw new ForbiddenException("This endpoint is for visitor accounts.");
        }
        return currentUser.GetUserId();
    }
}
