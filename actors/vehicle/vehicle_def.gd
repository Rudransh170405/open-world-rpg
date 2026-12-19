class_name VehicleDef
extends Resource
## Tuning for VehiclePawn (D-05: VehicleBody3D first). Starting values come from the audit's
## Jolt vehicle test; M1 step 8 tunes them in the handling playtest.

@export_group("Body")
@export var mass := 1200.0
@export var centre_of_mass := Vector3(0, -0.35, 0.1)   # low and slightly forward: stable
@export_group("Engine (N per traction wheel)")
@export var engine_force := 4500.0  # 0-100 km/h in ~6 s
@export var reverse_force := 2000.0
@export var top_speed := 45.0           # m/s (162 km/h); engine force fades to 0 here
@export var reverse_top_speed := 10.0
@export_group("Brakes")
@export var brake_force := 150.0   # 100->0 km/h in ~37 m
@export var handbrake_force := 120.0     # rear wheels only
@export var handbrake_rear_slip := 1.2   # rear friction while the handbrake is held
@export var coast_brake := 1.5           # engine braking with no input
@export_group("Steering")
@export var max_steer_deg := 32.0        # at standstill
@export var high_speed_steer_deg := 7.0  # at top_speed
@export var steer_rate := 3.0            # rad/s toward the wanted angle
@export_group("Wheels")
@export var wheel_radius := 0.35
@export var friction_slip := 2.5
@export var suspension_travel := 0.2
@export var suspension_stiffness := 40.0
@export var suspension_max_force := 12000.0
@export var damping_compression := 0.9
@export var damping_relaxation := 1.2
@export_group("Driver")
@export var max_exit_speed := 3.0        # m/s; above this F does nothing (no bailing out yet)
