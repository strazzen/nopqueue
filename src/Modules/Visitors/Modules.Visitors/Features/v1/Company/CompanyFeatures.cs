using FluentValidation;
using FSH.Framework.Core.Exceptions;
using FSH.Framework.Shared.Identity.Authorization;
using FSH.Framework.Shared.Persistence;
using FSH.Modules.Visitors.Contracts.Authorization;
using FSH.Modules.Visitors.Contracts.Dtos;
using FSH.Modules.Visitors.Contracts.v1;
using FSH.Modules.Visitors.Data;
using FSH.Modules.Visitors.Services;
using Mediator;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Routing;
using Microsoft.EntityFrameworkCore;

namespace FSH.Modules.Visitors.Features.v1.Company;

public sealed class SearchCompanyVisitorsQueryHandler(VisitorsDbContext db, VisitorsAccess access)
    : IQueryHandler<SearchCompanyVisitorsQuery, PagedResponse<VisitorCardDto>>
{
    public async ValueTask<PagedResponse<VisitorCardDto>> Handle(SearchCompanyVisitorsQuery query, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(query);
        string company = access.RequireCompanyId();
        var rows = db.CompanyLinks.AsNoTracking().Where(l => l.CompanyId == company)
            .Join(db.Profiles.AsNoTracking(), l => l.UserId, p => p.Id, (l, p) => new { Link = l, Profile = p });
        foreach (string word in (query.Search ?? string.Empty).Split(' ', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries))
        {
            string pattern = $"%{word}%";
            rows = rows.Where(r => EF.Functions.ILike(r.Profile.FirstName, pattern) || EF.Functions.ILike(r.Profile.LastName, pattern)
                || EF.Functions.ILike(r.Profile.Phone, pattern) || (r.Profile.Email != null && EF.Functions.ILike(r.Profile.Email, pattern)));
        }
        int total = await rows.CountAsync(cancellationToken).ConfigureAwait(false);
        var page = await rows.OrderByDescending(r => r.Link.LastSeenUtc)
            .Skip((query.PageNumber - 1) * query.PageSize).Take(query.PageSize)
            .ToListAsync(cancellationToken).ConfigureAwait(false);
        return new PagedResponse<VisitorCardDto>
        {
            Items = page.Select(r => r.Profile.ToCard(r.Link)).ToList(),
            PageNumber = query.PageNumber,
            PageSize = query.PageSize,
            TotalCount = total,
            TotalPages = (int)Math.Ceiling(total / (double)query.PageSize),
        };
    }
}

public sealed class GetCompanyVisitorQueryHandler(VisitorsDbContext db, VisitorsAccess access) : IQueryHandler<GetCompanyVisitorQuery, VisitorCardDto>
{
    public async ValueTask<VisitorCardDto> Handle(GetCompanyVisitorQuery query, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(query);
        string company = access.RequireCompanyId();
        var row = await db.CompanyLinks.AsNoTracking().Where(l => l.CompanyId == company && l.UserId == query.UserId)
            .Join(db.Profiles.AsNoTracking(), l => l.UserId, p => p.Id, (l, p) => new { Link = l, Profile = p })
            .FirstOrDefaultAsync(cancellationToken).ConfigureAwait(false);
        return row is null ? throw new NotFoundException("Visitor not found.") : row.Profile.ToCard(row.Link);
    }
}

public sealed class SearchCompanyVisitorsQueryValidator : AbstractValidator<SearchCompanyVisitorsQuery>
{
    public SearchCompanyVisitorsQueryValidator()
    {
        RuleFor(x => x.Search).MaximumLength(64);
        RuleFor(x => x.PageNumber).GreaterThanOrEqualTo(1);
        RuleFor(x => x.PageSize).InclusiveBetween(1, 200);
    }
}

public static class SearchCompanyVisitorsEndpoint
{
    internal static RouteHandlerBuilder MapSearchCompanyVisitorsEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("", (string? search, int pageNumber, int pageSize, IMediator mediator, CancellationToken ct) =>
                mediator.Send(new SearchCompanyVisitorsQuery(search, pageNumber, pageSize), ct))
            .WithName("SearchCompanyVisitors")
            .WithSummary("Company: visitors who took a ticket or an appointment with the company (paged)")
            .RequirePermission(VisitorsPermissions.Visitors.View);
}

public static class GetCompanyVisitorEndpoint
{
    internal static RouteHandlerBuilder MapGetCompanyVisitorEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/{userId:guid}", async (Guid userId, IMediator mediator, CancellationToken ct) =>
                TypedResults.Ok(await mediator.Send(new GetCompanyVisitorQuery(userId), ct)))
            .WithName("GetCompanyVisitor")
            .WithSummary("Company: a visitor of the company")
            .RequirePermission(VisitorsPermissions.Visitors.View);
}
