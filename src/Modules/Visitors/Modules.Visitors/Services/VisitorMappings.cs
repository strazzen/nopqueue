using FSH.Modules.Visitors.Contracts.Dtos;
using FSH.Modules.Visitors.Domain;

namespace FSH.Modules.Visitors.Services;

internal static class VisitorMappings
{
    public static VisitorProfileDto ToDto(this VisitorProfile p) =>
        new(p.Id, p.FirstName, p.LastName, p.Phone, p.Email, p.BirthDate);

    public static VisitorCardDto ToCard(this VisitorProfile p, CompanyLink link) =>
        new(p.Id, p.FirstName, p.LastName, p.Phone, p.Email, p.BirthDate, link.FirstSeenUtc, link.LastSeenUtc);
}
