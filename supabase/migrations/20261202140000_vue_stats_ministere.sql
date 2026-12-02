begin;

create or replace view public.vue_stats_ministere
with (security_barrier = true)
as
select
  p.etablissement_id,
  et.nom as nom_etablissement,
  e.matiere,
  count(distinct t.eleve_id)::integer as nombre_eleves_actifs,
  count(*)::integer as nombre_tentatives,
  round(avg(t.score), 2)::double precision as score_moyen
from public.tentative t
join public.profil p on p.id = t.eleve_id
join public.experience e on e.id = t.experience_id
join public.etablissement et on et.id = p.etablissement_id
where public.role_courant() = 'ministere'
group by p.etablissement_id, et.nom, e.matiere;

revoke all on public.vue_stats_ministere from public, anon, authenticated;
grant select on public.vue_stats_ministere to authenticated;

commit;
