-- Towers of Hanoi.  Moving N disks takes 2*moves(N-1) + 1 moves, so the
-- move count for 8 disks is 255.
-- I/O removed for BMC, and the recursion replaced by the equivalent loop.
-- The recursive form is kept in hanoi.adb, which the tool cannot translate
-- (see gcd_non_recursive.adb for why).
--
-- The loop bound is the literal 8 on purpose.  With a non-constant bound the
-- tool runtime-unrolls the loop and leaves the epilogue path unconstrained,
-- so an assertion after the loop is discharged by (not b_path) and a FALSE
-- property still reports SUCCESSFUL.
--
--   ./llvmbmc -u 12 -o /tmp/ examples/ada_fixed/hanoi_non_recursive.adb
--   expected: LLVM_BMC_VERIFICATION_SUCCESSFUL

procedure Hanoi_Non_Recursive is

   pragma Warnings (Off, "*8-bit Ada Boolean*");
   function assert (B : Boolean) return Boolean;
   pragma Import (C, assert, "assert");
   Ignore : Boolean;

   Moves : Short_Integer := 0;

begin
   for I in 1 .. 8 loop
      Moves := 2 * Moves + 1;
   end loop;
   Ignore := assert (Moves = 255);
end Hanoi_Non_Recursive;
