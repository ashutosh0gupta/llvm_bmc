-- A scaled and shifted sine, Amp * sin (Angle) + Bias, stays in its range.
-- expected: SUCCESSFUL

with Ada.Numerics.Generic_Elementary_Functions;

procedure Sin2 is

   type Float32 is digits 6;
   package Fun is new Ada.Numerics.Generic_Elementary_Functions (Float32);

   pragma Warnings (Off, "*8-bit Ada Boolean*");
   function assume (B : Boolean) return Boolean;
   pragma Import (C, assume, "assume");
   function nondet return Float32;
   pragma Import (C, nondet, "__VERIFIER_nondet_float");
   Ignore : Boolean;

   Angle, Wave : Float32;
   Amp  : constant Float32 := 8.0;
   Bias : constant Float32 := 2.0;

begin
   Angle := nondet;
   Ignore := assume (Angle >= -10.0 and Angle <= 10.0);
   Wave := Amp * Fun.Sin (Angle) + Bias;
   pragma Assert (Wave >= -6.0);
   pragma Assert (Wave <= 10.0);
end Sin2;
