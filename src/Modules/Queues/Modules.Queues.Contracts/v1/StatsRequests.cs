using FSH.Modules.Queues.Contracts.Dtos;
using Mediator;

namespace FSH.Modules.Queues.Contracts.v1;

/// <summary>Per-service figures for the site between two local dates (inclusive, max 92 days).</summary>
public sealed record GetQueueStatsQuery(Guid SiteId, DateOnly From, DateOnly To) : IQuery<QueueStatsDto>;
