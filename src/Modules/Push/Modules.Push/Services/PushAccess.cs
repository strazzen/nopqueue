using FSH.Framework.Core.Context;
using FSH.Framework.Core.Exceptions;
using FSH.Modules.Visitors.Contracts;

namespace FSH.Modules.Push.Services;

/// <summary>The calling visitor (visitors tenant): the account id is the visitor id. 403 for staff accounts.</summary>
public sealed class PushAccess(ICurrentUser currentUser)
{
    public Task<Guid> RequirePlayerIdAsync(CancellationToken cancellationToken)
    {
        if (!string.Equals(currentUser.GetTenant(), VisitorsConstants.TenantId, StringComparison.OrdinalIgnoreCase))
        {
            throw new ForbiddenException("This endpoint is for visitor accounts. Sign in with the visitors tenant.");
        }
        return Task.FromResult(currentUser.GetUserId());
    }
}
