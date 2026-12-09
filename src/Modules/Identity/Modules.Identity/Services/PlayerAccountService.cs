using System.Collections.ObjectModel;
using System.Text;
using Finbuckle.MultiTenant.Abstractions;
using FSH.Framework.Core.Exceptions;
using FSH.Framework.Jobs.Services;
using FSH.Framework.Mailing;
using FSH.Framework.Mailing.Services;
using FSH.Framework.Shared.Multitenancy;
using FSH.Framework.Storage.Services;
using FSH.Modules.Identity.Contracts.Services;
using FSH.Modules.Identity.Domain;
using FSH.Modules.Visitors.Contracts;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.WebUtilities;

namespace FSH.Modules.Identity.Services;

public sealed class PlayerAccountService(
    UserManager<FshUser> userManager,
    IMultiTenantContextAccessor<AppTenantInfo> tenantAccessor,
    IJobService jobService,
    IMailService mailService,
    IStorageService storageService,
    IHttpContextAccessor httpContextAccessor) : IPlayerAccountService
{
    private const string DeletionPurpose = "NopQueueDeleteAccount";

    public async Task<bool> CheckPasswordAsync(Guid userId, string password, CancellationToken cancellationToken = default)
    {
        FshUser? user = await FindPlayerAsync(await FindByIdAsync(userId).ConfigureAwait(false)).ConfigureAwait(false);
        return user is not null && await userManager.CheckPasswordAsync(user, password).ConfigureAwait(false);
    }

    public async Task SendDeletionLinkAsync(string email, string pageUrl, CancellationToken cancellationToken = default)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(pageUrl);
        FshUser? user = await FindPlayerAsync(await userManager.FindByEmailAsync(email).ConfigureAwait(false)).ConfigureAwait(false);
        if (user is null || string.IsNullOrWhiteSpace(user.Email))
        {
            return;
        }

        string token = await userManager
            .GenerateUserTokenAsync(user, TokenOptions.DefaultProvider, DeletionPurpose)
            .ConfigureAwait(false);
        token = WebEncoders.Base64UrlEncode(Encoding.UTF8.GetBytes(token));

        // After the #: email and token stay in the browser, out of the web server's logs.
        string language = NopQueueAccountEmails.LanguageOf(httpContextAccessor.HttpContext);
        string link = $"{pageUrl}#email={Uri.EscapeDataString(user.Email)}&token={token}&lang={language}";
        var (subject, body) = NopQueueAccountEmails.AccountDeletion(language, link);
        var mailRequest = new MailRequest(new Collection<string> { user.Email }, subject, body);
        jobService.Enqueue("email", () => mailService.SendAsync(mailRequest, CancellationToken.None));
    }

    public async Task<PlayerAccountRef?> FindByDeletionTokenAsync(string email, string token, CancellationToken cancellationToken = default)
    {
        FshUser? user = await FindPlayerAsync(await userManager.FindByEmailAsync(email).ConfigureAwait(false)).ConfigureAwait(false);
        if (user is null || string.IsNullOrWhiteSpace(user.Email))
        {
            return null;
        }

        string decoded;
        try
        {
            decoded = Encoding.UTF8.GetString(WebEncoders.Base64UrlDecode(token));
        }
        catch (FormatException)
        {
            return null;
        }

        bool valid = await userManager
            .VerifyUserTokenAsync(user, TokenOptions.DefaultProvider, DeletionPurpose, decoded)
            .ConfigureAwait(false);
        return valid ? new PlayerAccountRef(Guid.Parse(user.Id), user.Email) : null;
    }

    public async Task DeleteAsync(Guid userId, CancellationToken cancellationToken = default)
    {
        FshUser? found = await FindByIdAsync(userId).ConfigureAwait(false);
        if (found is null)
        {
            return;
        }
        FshUser user = await FindPlayerAsync(found).ConfigureAwait(false)
            ?? throw new ForbiddenException("Only player accounts can be deleted this way.");

        if (user.ImageUrl is not null)
        {
            await storageService.RemoveAsync(user.ImageUrl.ToString(), cancellationToken).ConfigureAwait(false);
        }

        // Sessions, roles and password history go with the user (cascade).
        IdentityResult result = await userManager.DeleteAsync(user).ConfigureAwait(false);
        if (!result.Succeeded)
        {
            throw new CustomException("The account could not be deleted.", result.Errors.Select(e => e.Description).ToList());
        }
    }

    private async Task<FshUser?> FindByIdAsync(Guid userId)
    {
        EnsurePlayersTenant();
        return await userManager.FindByIdAsync(userId.ToString()).ConfigureAwait(false);
    }

    /// <summary>The user if it is a player, so staff and administrators can never go through here.</summary>
    private async Task<FshUser?> FindPlayerAsync(FshUser? user)
    {
        EnsurePlayersTenant();
        return user is not null && await userManager.IsInRoleAsync(user, VisitorsConstants.VisitorRole).ConfigureAwait(false)
            ? user
            : null;
    }

    private void EnsurePlayersTenant()
    {
        if (!string.Equals(tenantAccessor.MultiTenantContext?.TenantInfo?.Id, VisitorsConstants.TenantId, StringComparison.OrdinalIgnoreCase))
        {
            throw new ForbiddenException("This is for player accounts.");
        }
    }
}
