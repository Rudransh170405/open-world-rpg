# City vision (your direction, 2026-12-19)

The goal is an end-to-end game whose city feels **alive**, not a greybox. When you said "lamp
posts" in M2 that was an example of street detail, not the whole list. Every later pass on the
city starts from this page. We come back to it after the next milestone (you chose to move on).

## Streets (everything that isn't a building)

- **Road surface:** lane markings, crosswalks, stop lines, manholes; sidewalks with kerbs,
  driveways and corner ramps.
- **Junctions:** traffic lights (later working with traffic, M3), stop and street-name signs, bus
  stops with shelters, benches, bins, fire hydrants, post boxes, phone/info booths.
- **Greenery:** street trees in pits, planters, hedges, grass verges.
- **Parked life:** parked cars along kerbs, bikes, a food truck, café tables, newspaper stands.
- **Night:** lamp posts that actually light the street (with M6 day/night).

## Buildings with a purpose

Not empty boxes. Each lot gets a type, with a recognisable shape, colour, sign and ground floor:

- **Civic:** hospital (with ambulance bay), police station, fire station, school, city hall,
  library.
- **Commercial:** shops with awnings and shop windows, restaurants, a mall, a gas station, a
  car dealer, a hotel, an office tower downtown.
- **Homes:** apartment blocks, terraced houses towards the edges.
- **Open space:** a park (paths, trees, pond, benches), a plaza with a fountain, a sports court,
  a parking lot, a construction site.

Some of these become mission and gameplay places: the hospital respawn, the police station for
the wanted system (M3), shops (M5).

## Districts

Downtown (towers, offices, plaza), a commercial strip, residential blocks, an industrial edge
(warehouses, yards). Each district has its own palette, building heights and street furniture.

## Life (later milestones, as planned)

Traffic and pedestrians (M3), ambient city audio, music and engine sounds (M6), the art pass
(M7). Until then the content above can be built as greybox-quality but **varied and purposeful**.

## How

The city builder already places everything from a seed per cell. Building types, districts and
street furniture extend it (data tables of prop kinds and building archetypes), so the city
stays reproducible, streamable and within the memory budget measured in M2.
