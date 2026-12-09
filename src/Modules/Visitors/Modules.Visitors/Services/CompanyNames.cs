using Finbuckle.MultiTenant.Abstractions;
using FSH.Framework.Shared.Multitenancy;

namespace FSH.Modules.Visitors.Services;

public sealed class CompanyNames(IMultiTenantStore<AppTenantInfo> tenantStore)
{
    public async Task<Func<string, string>> LookupAsync()
    {
        IEnumerable<AppTenantInfo> all = await tenantStore.GetAllAsync().ConfigureAwait(false);
        Dictionary<string, string> names = all.ToDictionary(t => t.Id!, t => t.Name ?? t.Id!, StringComparer.OrdinalIgnoreCase);
        return id => names.TryGetValue(id, out string? name) ? name : id;
    }
}
