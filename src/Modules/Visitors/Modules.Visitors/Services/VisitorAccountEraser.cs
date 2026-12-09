using FSH.Modules.Identity.Contracts.Services;
using FSH.Modules.Visitors.Contracts;
using FSH.Modules.Visitors.Contracts.Dtos;
using FSH.Modules.Visitors.Data;
using Microsoft.EntityFrameworkCore;

namespace FSH.Modules.Visitors.Services;

/// <summary>
/// Deletes a visitor for good: every module erases its data, then the profile and the company links,
/// last the account. Each step saves on its own, so a deletion stopped halfway can simply be repeated.
/// </summary>
public sealed class VisitorAccountEraser(VisitorsDbContext db, IEnumerable<IVisitorDataEraser> erasers, IPlayerAccountService accounts)
{
    public async Task<AccountDeletionResultDto> EraseAsync(Guid userId, CancellationToken cancellationToken)
    {
        foreach (IVisitorDataEraser eraser in erasers)
        {
            await eraser.EraseAsync(userId, cancellationToken).ConfigureAwait(false);
        }
        await db.CompanyLinks.Where(l => l.UserId == userId).ExecuteDeleteAsync(cancellationToken).ConfigureAwait(false);
        await db.Profiles.Where(p => p.Id == userId).ExecuteDeleteAsync(cancellationToken).ConfigureAwait(false);
        await accounts.DeleteAsync(userId, cancellationToken).ConfigureAwait(false);
        return new AccountDeletionResultDto(true, false);
    }
}
