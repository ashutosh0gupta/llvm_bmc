-- This program computes inverse tan values of 38 float numbers starting from
-- 0.025 with an increment of 0.25 by calling the math function Arctan.
-- Demonstration of arithmetic accuracy.
-- I/O removed for BMC: the computed values are checked with assert() instead
-- of being printed.

with Ada.Numerics.Generic_Elementary_Functions;

procedure Atan is

   pragma Warnings (Off, "*8-bit Ada Boolean*");
   function assert (B : Boolean) return Boolean;
   pragma Import (C, assert, "assert");
   Ignore : Boolean;

   type FLOAT32 is new Float;
   package F32_Math is new Ada.Numerics.Generic_Elementary_Functions (FLOAT32);

   A, B, INC : FLOAT32;

begin
   A   := 0.025;
   INC := 0.25;
   for I in Short_Integer range 0 .. 37 loop
      B := F32_Math.Arctan (A);
      -- Arctan is strictly increasing and bounded by pi/2 on positive input.
      Ignore := assert (B > 0.0);
      Ignore := assert (B < 1.5708);
      A := A + INC;
   end loop;
end Atan;
