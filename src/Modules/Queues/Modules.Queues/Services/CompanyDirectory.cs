using Finbuckle.MultiTenant.Abstractions;
using FSH.Framework.Shared.Multitenancy;
using FSH.Modules.Visitors.Contracts;

namespace FSH.Modules.Queues.Services;

/// <summary>The companies: every active tenant except the platform (root) and the shared visitors tenant.</summary>
public sealed class CompanyDirectory(IMultiTenantStore<AppTenantInfo> tenantStore)
{
    /// <summary>Names of the active companies by tenant id.</summary>
    public async Task<Dictionary<string, string>> ActiveCompaniesAsync()
    {
        IEnumerable<AppTenantInfo> all = await tenantStore.GetAllAsync().ConfigureAwait(false);
        return all
            .Where(t => t.IsActive && IsCompany(t.Id))
            .ToDictionary(t => t.Id!, t => t.Name ?? t.Id!, StringComparer.OrdinalIgnoreCase);
    }

    public static bool IsCompany(string? tenantId) =>
        !string.IsNullOrWhiteSpace(tenantId)
        && !string.Equals(tenantId, MultitenancyConstants.Root.Id, StringComparison.OrdinalIgnoreCase)
        && !string.Equals(tenantId, VisitorsConstants.TenantId, StringComparison.OrdinalIgnoreCase);
}
