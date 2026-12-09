using FSH.Framework.Shared.Constants;
using FSH.Framework.Shared.Identity.Claims;
using FSH.Modules.Identity.Data;
using FSH.Modules.Identity.Domain;
using FSH.Modules.Visitors.Contracts;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;

namespace FSH.Modules.Identity.Authorization;

/// <summary>
/// NopQueue, visitors tenant only: every visitor account holds the <see cref="VisitorsConstants.VisitorRole"/>,
/// which carries no permission (the club staff's Basic role would let a player list every account
/// through the kit's user endpoints). Creates the role, strips any permission added to it, and moves
/// accounts still on Basic (registered before this rule) to Player. Admins are left alone.
/// Idempotent; runs with <see cref="RolePermissionSyncer"/> in the visitors tenant context.
/// </summary>
public sealed class PlayerRoleSync(
    IdentityDbContext context,
    RoleManager<FshRole> roleManager,
    UserManager<FshUser> userManager,
    ILogger<PlayerRoleSync> logger)
{
    /// <summary>Returns how many changes were made (to drop the permission cache when > 0).</summary>
    public async Task<int> SyncAsync(CancellationToken cancellationToken)
    {
        int changes = 0;
        int moved = 0;

        FshRole? role = await roleManager.FindByNameAsync(VisitorsConstants.VisitorRole).ConfigureAwait(false);
        if (role is null)
        {
            role = new FshRole(VisitorsConstants.VisitorRole, "Visitor accounts: no permissions");
            await roleManager.CreateAsync(role).ConfigureAwait(false);
            changes++;
        }

        List<FshRoleClaim> permissions = await context.RoleClaims
            .Where(rc => rc.RoleId == role.Id && rc.ClaimType == ClaimConstants.Permission)
            .ToListAsync(cancellationToken)
            .ConfigureAwait(false);
        if (permissions.Count > 0)
        {
            context.RoleClaims.RemoveRange(permissions);
            await context.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
            changes += permissions.Count;
        }

        IList<FshUser> basicUsers = await userManager.GetUsersInRoleAsync(RoleConstants.Basic).ConfigureAwait(false);
        foreach (FshUser user in basicUsers)
        {
            if (await userManager.IsInRoleAsync(user, RoleConstants.Admin).ConfigureAwait(false))
            {
                continue;
            }

            await userManager.RemoveFromRoleAsync(user, RoleConstants.Basic).ConfigureAwait(false);
            if (!await userManager.IsInRoleAsync(user, VisitorsConstants.VisitorRole).ConfigureAwait(false))
            {
                await userManager.AddToRoleAsync(user, VisitorsConstants.VisitorRole).ConfigureAwait(false);
            }
            moved++;
        }

        changes += moved;
        if (changes > 0 && logger.IsEnabled(LogLevel.Information))
        {
            logger.LogInformation(
                "Players tenant: Player role synced ({Permissions} permission(s) removed, {Users} account(s) moved from Basic)",
                permissions.Count,
                moved);
        }

        return changes;
    }
}
