namespace FSH.Modules.Identity.Contracts.Services;

/// <summary>A visitor account of the visitors tenant, found through a deletion link.</summary>
public sealed record PlayerAccountRef(Guid UserId, string Email);

/// <summary>
/// Deleting a player's own account for good (the kit's user deletion only deactivates). Works only in the
/// visitors tenant and only on accounts with the Visitor role: never on staff or administrators.
/// </summary>
public interface IPlayerAccountService
{
    Task<bool> CheckPasswordAsync(Guid userId, string password, CancellationToken cancellationToken = default);

    /// <summary>Emails a link to <paramref name="pageUrl"/>; does nothing, silently, if there is no such player.</summary>
    Task SendDeletionLinkAsync(string email, string pageUrl, CancellationToken cancellationToken = default);

    /// <summary>The account of a valid deletion link; null when the link is wrong or expired.</summary>
    Task<PlayerAccountRef?> FindByDeletionTokenAsync(string email, string token, CancellationToken cancellationToken = default);

    Task DeleteAsync(Guid userId, CancellationToken cancellationToken = default);
}
