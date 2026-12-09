using FluentValidation;
using FSH.Framework.Core.Exceptions;
using FSH.Modules.Visitors.Contracts.Dtos;
using FSH.Modules.Visitors.Contracts.v1;
using FSH.Modules.Visitors.Data;
using FSH.Modules.Visitors.Domain;
using FSH.Modules.Visitors.Services;
using Mediator;
using Microsoft.EntityFrameworkCore;

namespace FSH.Modules.Visitors.Features.v1.Internal;

public sealed class LinkVisitorToCompanyCommandHandler(VisitorsDbContext db, TimeProvider clock) : ICommandHandler<LinkVisitorToCompanyCommand, Unit>
{
    public async ValueTask<Unit> Handle(LinkVisitorToCompanyCommand command, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(command);
        if (!await db.Profiles.AnyAsync(p => p.Id == command.UserId, cancellationToken).ConfigureAwait(false))
        {
            throw new CustomException("Complete your profile first.", ["visitors.profile.required"], System.Net.HttpStatusCode.Conflict);
        }
        DateTime now = clock.GetUtcNow().UtcDateTime;
        CompanyLink? link = await db.CompanyLinks
            .FirstOrDefaultAsync(l => l.UserId == command.UserId && l.CompanyId == command.CompanyId, cancellationToken).ConfigureAwait(false);
        if (link is null)
        {
            db.CompanyLinks.Add(CompanyLink.Create(command.UserId, command.CompanyId, now));
        }
        else
        {
            link.Seen(now);
        }
        try
        {
            await db.SaveChangesAsync(cancellationToken).ConfigureAwait(false);
        }
        catch (DbUpdateException) when (link is null)
        {
            // Two tickets at the same moment: the other request created the link.
        }
        return Unit.Value;
    }
}

public sealed class GetCompanyVisitorCardsQueryHandler(VisitorsDbContext db)
    : IQueryHandler<GetCompanyVisitorCardsQuery, IReadOnlyDictionary<Guid, VisitorCardDto>>
{
    public async ValueTask<IReadOnlyDictionary<Guid, VisitorCardDto>> Handle(GetCompanyVisitorCardsQuery query, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(query);
        if (query.UserIds.Count == 0) return new Dictionary<Guid, VisitorCardDto>();
        List<Guid> ids = query.UserIds.Distinct().ToList();
        var rows = await db.CompanyLinks.AsNoTracking()
            .Where(l => l.CompanyId == query.CompanyId && ids.Contains(l.UserId))
            .Join(db.Profiles.AsNoTracking(), l => l.UserId, p => p.Id, (l, p) => new { Link = l, Profile = p })
            .ToListAsync(cancellationToken).ConfigureAwait(false);
        return rows.ToDictionary(r => r.Profile.Id, r => r.Profile.ToCard(r.Link));
    }
}

public sealed class LinkVisitorToCompanyCommandValidator : AbstractValidator<LinkVisitorToCompanyCommand>
{
    public LinkVisitorToCompanyCommandValidator()
    {
        RuleFor(x => x.UserId).NotEmpty();
        RuleFor(x => x.CompanyId).Must(VisitorsAccess.IsCompany).WithMessage("Not a company.");
    }
}
