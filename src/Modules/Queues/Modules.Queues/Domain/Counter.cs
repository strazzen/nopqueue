using FSH.Framework.Core.Domain;
using FSH.Modules.Queues.Contracts.Dtos;

namespace FSH.Modules.Queues.Domain;

/// <summary>
/// A desk (Sportello) or a room (Ambulatorio) that calls visitors of one or more services.
/// Open = someone is working there: only open counters call, and they drive the wait estimate.
/// </summary>
public sealed class Counter : AggregateRoot<Guid>, IGlobalEntity
{
    public const int MaxNameLength = 60;

    private readonly List<CounterService> _services = [];

    public string TenantId { get; private set; } = default!;
    public Guid SiteId { get; private set; }
    public string Name { get; private set; } = default!;
    public CounterKind Kind { get; private set; }
    public bool IsActive { get; private set; }
    public bool IsOpen { get; private set; }
    public int SortOrder { get; private set; }
    public IReadOnlyCollection<CounterService> Services => _services;

    private Counter() { }

    public static Counter Create(string tenantId, Guid siteId, string name, CounterKind kind, int sortOrder, IEnumerable<Guid> serviceIds)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(tenantId);
        var counter = new Counter { Id = Guid.CreateVersion7(), TenantId = tenantId, SiteId = siteId };
        counter.Update(name, kind, sortOrder, true, serviceIds);
        return counter;
    }

    public void Update(string name, CounterKind kind, int sortOrder, bool isActive, IEnumerable<Guid> serviceIds)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(name);
        ArgumentNullException.ThrowIfNull(serviceIds);
        Name = name.Trim();
        Kind = kind;
        SortOrder = sortOrder;
        IsActive = isActive;
        if (!isActive) IsOpen = false;
        var wanted = serviceIds.Distinct().ToHashSet();
        _services.RemoveAll(s => !wanted.Contains(s.ServiceId));
        foreach (var id in wanted.Where(id => _services.All(s => s.ServiceId != id)))
        {
            _services.Add(new CounterService(Id, id));
        }
    }

    public IReadOnlyList<Guid> ServiceIds => _services.Select(s => s.ServiceId).ToList();

    public void Open()
    {
        if (!IsActive) throw new QueueRuleException("The counter is disabled.");
        IsOpen = true;
    }

    public void Close() => IsOpen = false;
}

public sealed class CounterService : IGlobalEntity
{
    public Guid CounterId { get; private set; }
    public Guid ServiceId { get; private set; }

    private CounterService() { }

    internal CounterService(Guid counterId, Guid serviceId)
    {
        CounterId = counterId;
        ServiceId = serviceId;
    }
}
