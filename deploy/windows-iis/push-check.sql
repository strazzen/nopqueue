-- Why a player receives no push: devices registered by the app and notification preferences.
-- Use: psql -h localhost -p 5433 -U nopqueue_app -d nopqueue_prod -v nome="'Mario'" -f push-check.sql
-- (nome = first name, last name or contact email, or part of it)
select p."FirstName", p."LastName", p."ContactEmail",
       d."Platform", d."Language", d."UpdatedAtUtc" as "DeviceUpdatedUtc", left(d."Token", 12) as "Token",
       coalesce(pr."Announcements"::text, 'true (default)') as "Announcements",
       coalesce(pr."Messages"::text, 'true (default)') as "Messages"
from members."Players" p
left join push."Devices" d on d."PlayerId" = p."Id"
left join push."Preferences" pr on pr."PlayerId" = p."Id"
where p."FirstName" ilike '%' || :nome || '%'
   or p."LastName" ilike '%' || :nome || '%'
   or p."ContactEmail" ilike '%' || :nome || '%'
order by p."LastName", d."UpdatedAtUtc" desc;
