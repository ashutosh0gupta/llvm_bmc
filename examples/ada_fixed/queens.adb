-- Program to demonstrate the 8 Queens problem. Demonstrates the use of
-- recursive procedures, arrays, loop stmts and exit when stmt.
-- I/O removed for BMC: the solution count is checked with assert() instead
-- of the solutions being printed.

procedure Queens is

   pragma Warnings (Off, "*8-bit Ada Boolean*");
   function assert (B : Boolean) return Boolean;
   pragma Import (C, assert, "assert");
   Ignore : Boolean;

   type ARR1 is array (Short_Integer range 0 .. 7) of Short_Integer;
   type ARR2 is array (Short_Integer range 0 .. 7) of Boolean;
   type ARR3 is array (Short_Integer range -7 .. 7) of Boolean;
   type ARR4 is array (Short_Integer range 0 .. 14) of Boolean;

   X    : ARR1;   -- for rowwise movement
   COL  : ARR2;   -- for columnwise movement
   UP   : ARR3;   -- for diagonal movement
   DOWN : ARR4;   -- for diagonal movement

   N, K  : Short_Integer := 0;
   COUNT : Short_Integer := 0;

   procedure GENERATE is  -- Recursive procedure (placing of 8 Queens)
      H : Short_Integer;
   begin
      H := 0;
      loop
         if COL (H) and UP (N - H) and DOWN (N + H) then
            X (N) := H;
            COL (H) := FALSE;
            UP (N - H) := FALSE;
            DOWN (N + H) := FALSE;
            N := N + 1;
            if (N = 8) then
               COUNT := COUNT + 1;
            else
               GENERATE;
            end if;
            N := N - 1;
            DOWN (N + H) := TRUE;
            UP (N - H) := TRUE;
            COL (H) := TRUE;
         end if;
         H := H + 1;
         exit when H = 8;
      end loop;
   end GENERATE;

begin  -- Main Program starts here
   N := 0;
   K := 0;
   loop
      COL (K) := TRUE;
      K := K + 1;
      exit when K = 8;
   end loop;
   K := 0;
   loop
      UP (K - 7) := TRUE;
      DOWN (K) := TRUE;
      K := K + 1;
      exit when K = 15;
   end loop;
   GENERATE;
   Ignore := assert (COUNT = 92);
end Queens;
