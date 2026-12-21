-- This program solves the problem of Towers of Hanoi.
-- Demonstration of recursion and if stmt.
-- I/O removed for BMC: the disk count is fixed and the number of moves
-- performed is checked with assert() instead of being printed.

procedure Hanoi is

   pragma Warnings (Off, "*8-bit Ada Boolean*");
   function assert (B : Boolean) return Boolean;
   pragma Import (C, assert, "assert");
   Ignore : Boolean;

   function Hano (N, A, B, C : Short_Integer) return Short_Integer is
   begin
      if N > 1 then
         return Hano (N - 1, A, C, B) + 1 + Hano (N - 1, C, B, A);
      else
         return 1;
      end if;
   end Hano;

begin
   Ignore := assert (Hano (3, 1, 2, 3) = 7);
end Hanoi;
