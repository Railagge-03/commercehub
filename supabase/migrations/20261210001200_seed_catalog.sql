begin;

-- Seed catalog from Tanaman.md (names + scientific names + category only).
-- Prices and stock are NOT seeded: variants/inventory are added later with real data.
-- Photos for a subset are served from public/foto-tanaman by slug.

-- Ensure one store exists for the seed to attach to.
insert into public.stores (name, slug, origin_address)
values ('Toko Tanaman', 'toko-tanaman', '{}')
on conflict (slug) do nothing;

with store as (select id from public.stores where slug = 'toko-tanaman'),
cats(category, slug, sort_order) as (
  values ('Indoor','indoor',1), ('Outdoor','outdoor',2),
         ('Hias Daun','hias-daun',3), ('Gantung','gantung',4)
)
insert into public.categories (store_id, name, slug, sort_order)
select store.id, cats.category, cats.slug, cats.sort_order from store, cats
on conflict (store_id, slug) do nothing;

with store as (select id from public.stores where slug = 'toko-tanaman'),
rows(name, sci, cat, slug) as (
  values
  ('Monstera Deliciosa','Monstera deliciosa','indoor','monstera-deliciosa'),
  ('Janda Bolong','Monstera adansonii','indoor','janda-bolong'),
  ('Sri Rejeki','Aglaonema commutatum','indoor','sri-rejeki'),
  ('Philodendron Pink Princess','Philodendron erubescens','indoor','philodendron-pink-princess'),
  ('Peace Lily','Spathiphyllum wallisii','indoor','peace-lily'),
  ('Calathea','Goeppertia ornata','indoor','calathea'),
  ('Lidah Mertua','Dracaena trifasciata','indoor','lidah-mertua'),
  ('Sirih Gading','Epipremnum aureum','indoor','sirih-gading'),
  ('Rubber Plant','Ficus elastica','indoor','rubber-plant'),
  ('ZZ Plant','Zamioculcas zamiifolia','indoor','zz-plant'),
  ('Bougenville','Bougainvillea glabra','outdoor','bougenville'),
  ('Kembang Sepatu','Hibiscus rosa-sinensis','outdoor','kembang-sepatu'),
  ('Kamboja Jepang','Adenium obesum','outdoor','kamboja-jepang'),
  ('Petunia','Petunia atkinsiana','outdoor','petunia'),
  ('Pucuk Merah','Syzygium myrtifolium','outdoor','pucuk-merah'),
  ('Bunga Kertas','Bougainvillea spectabilis','outdoor','bunga-kertas'),
  ('Melati','Jasminum sambac','outdoor','melati'),
  ('Mawar Mini','Rosa chinensis','outdoor','mawar-mini'),
  ('Lavender','Lavandula angustifolia','outdoor','lavender'),
  ('Euphorbia','Euphorbia milii','outdoor','euphorbia'),
  ('Keladi Hias','Caladium bicolor','hias-daun','keladi-hias'),
  ('Kuping Gajah','Anthurium crystallinum','hias-daun','kuping-gajah'),
  ('Alocasia Polly','Alocasia amazonica','hias-daun','alocasia-polly'),
  ('Fittonia','Fittonia albivenis','hias-daun','fittonia'),
  ('Calathea Makoyana','Goeppertia makoyana','hias-daun','calathea-makoyana'),
  ('Dieffenbachia','Dieffenbachia seguine','hias-daun','dieffenbachia'),
  ('Syngonium','Syngonium podophyllum','hias-daun','syngonium'),
  ('Anthurium','Anthurium andraeanum','hias-daun','anthurium'),
  ('String of Pearls','Curio rowleyanus','gantung','string-of-pearls'),
  ('Daun Dollar','Dischidia nummularia','gantung','daun-dollar'),
  ('Adam Hawa','Tradescantia spathacea','gantung','adam-hawa'),
  ('English Ivy','Hedera helix','gantung','english-ivy'),
  ('Lili Paris','Chlorophytum comosum','gantung','lili-paris'),
  ('Tradescantia Zebrina','Tradescantia zebrina','gantung','tradescantia-zebrina'),
  ('Sirih Gading Gantung','Epipremnum aureum','gantung','sirih-gading-gantung')
)
insert into public.products (store_id, slug, name, scientific_name, sales_mode, publication_status)
select store.id, rows.slug, rows.name, rows.sci, 'variant_pack', 'active' from store, rows
on conflict (store_id, slug) do nothing;

insert into public.product_categories (store_id, product_id, category_id)
select p.store_id, p.id, c.id
from public.products p
join (values
  ('monstera-deliciosa','indoor'),('janda-bolong','indoor'),('sri-rejeki','indoor'),
  ('philodendron-pink-princess','indoor'),('peace-lily','indoor'),('calathea','indoor'),
  ('lidah-mertua','indoor'),('sirih-gading','indoor'),('rubber-plant','indoor'),('zz-plant','indoor'),
  ('bougenville','outdoor'),('kembang-sepatu','outdoor'),('kamboja-jepang','outdoor'),
  ('petunia','outdoor'),('pucuk-merah','outdoor'),('bunga-kertas','outdoor'),('melati','outdoor'),
  ('mawar-mini','outdoor'),('lavender','outdoor'),('euphorbia','outdoor'),
  ('keladi-hias','hias-daun'),('kuping-gajah','hias-daun'),('alocasia-polly','hias-daun'),
  ('fittonia','hias-daun'),('calathea-makoyana','hias-daun'),('dieffenbachia','hias-daun'),
  ('syngonium','hias-daun'),('anthurium','hias-daun'),
  ('string-of-pearls','gantung'),('daun-dollar','gantung'),('adam-hawa','gantung'),
  ('english-ivy','gantung'),('lili-paris','gantung'),('tradescantia-zebrina','gantung'),
  ('sirih-gading-gantung','gantung')
) as m(pslug, cslug) on m.pslug = p.slug
join public.categories c on c.store_id = p.store_id and c.slug = m.cslug
on conflict (product_id, category_id) do nothing;

commit;
