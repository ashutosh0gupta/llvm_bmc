--NOTE: this file is a duplicate of day.adb in the original benchmark set --
--it contains the day-of-week program, not an Easter-date computation. The
--unit has been renamed to "easter" only so that it matches the file name.
--
--I/O removed for BMC: dd/mm/yy are left unassigned so they act as
--non-deterministic inputs, constrained by assume().

procedure easter is

   pragma Warnings (Off, "*8-bit Ada Boolean*");
   pragma Warnings (Off, "*is read but never assigned*");
   function assume (B : Boolean) return Boolean;
   pragma Import (C, assume, "assume");
   function assert (B : Boolean) return Boolean;
   pragma Import (C, assert, "assert");
   Ignore : Boolean;

   mm,dd,yy,month,year : short_integer;
   cent,offset,n : short_integer;
begin
   Ignore := assume (dd in 1 .. 31);
   Ignore := assume (mm in 1 .. 12);
   Ignore := assume (yy in 1900 .. 2100);
   case mm is
      when 1 | 2 =>
          month := mm + 10;
          year := yy - 1;
      when others =>
          month :=  mm - 2;
          year := yy;
   end case;
   cent := year / 100;
--   offset := year mod 100;
   offset := year rem 100;

   n := (13 * month - 1) / 5 + dd + offset + offset / 4 + cent / 4;
   n := n - 2 * cent + 77;
   n := n - 7 * (n / 7);
   case n is
      when 0 => null;   -- put("sunday");
      when 1 => null;   -- put("monday");
      when 2 => null;   -- put("tuesday");
      when 3 => null;   -- put("wednesday");
      when 4 => null;   -- put("thursday");
      when 5 => null;   -- put("friday");
      when 6 => null;   -- put("saturday");
      when others => null;
   end case;
   Ignore := assert (n in 0 .. 6);
end easter;
