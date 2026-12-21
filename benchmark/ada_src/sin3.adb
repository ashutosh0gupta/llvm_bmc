-- Adds up the sine of two unknown angles in a loop: the total stays
-- between -2 and 2.
-- expected: SUCCESSFUL

with Ada.Numerics.Generic_Elementary_Functions;

procedure Sin3 is

   type Float32 is digits 6;
   package Fun is new Ada.Numerics.Generic_Elementary_Functions (Float32);

   pragma Warnings (Off, "*8-bit Ada Boolean*");
   function assume (B : Boolean) return Boolean;
   pragma Import (C, assume, "assume");
   function nondet return Float32;
   pragma Import (C, nondet, "__VERIFIER_nondet_float");
   Ignore : Boolean;

   Angle : Float32;
   Total : Float32 := 0.0;

begin
   for I in 1 .. 2 loop
      Angle := nondet;
      Ignore := assume (Angle >= -10.0 and Angle <= 10.0);
      Total := Total + Fun.Sin (Angle);
   end loop;
   pragma Assert (Total >= -2.0 and Total <= 2.0);
end Sin3;
