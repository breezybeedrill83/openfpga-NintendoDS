/* gbaslot.nds, ARM9: the GBA slot as the Pokemon games use it: the header, the flash's ID, a save byte in each bank, then
   one sector erased and 64 bytes programmed. For sim/pocket_ds with +gbaslot=3 +grom= +gsv= (nds_gbaslot mode 3): the ROM
   is words 0x47424100 + n with the header's 0x96, the save words 0x53560000 + n. */
#include "../common/con.h"
#include "../common/results.h"
#define S 0x0A000000
static void cmd(u32 c) { R8(S + 0x5555) = 0xAA; R8(S + 0x2AAA) = 0x55; R8(S + 0x5555) = c; }
static void bank(u32 b) { cmd(0xB0); R8(S) = b; }
static u32 w8(u32 a) { return R8(a) | R8(a + 1) << 8 | R8(a + 2) << 16 | (u32)R8(a + 3) << 24; }
int main(void)
{
    con_init();
    res_begin("GBA SLOT, FILES", 9);
    res_check(0, "rom word", R32(0x08000004), 0x47424101);
    res_check(1, "rom half", R16(0x080000B2), 0x0096);
    res_check(2, "rom last", R32(0x080001FC), 0x4742417F);
    cmd(0x90);
    res_check(3, "id", R8(S) | R8(S + 1) << 8, 0x09C2);
    cmd(0xF0);
    res_check(4, "bank 0", w8(S + 0x1230), 0x5356048C);
    bank(1);
    res_check(5, "bank 1", w8(S + 0x1230), 0x5356448C);
    cmd(0x80); R8(S + 0x5555) = 0xAA; R8(S + 0x2AAA) = 0x55; R8(S + 0x3000) = 0x30;
    res_check(6, "erased", w8(S + 0x3FFC) & w8(S + 0x3000), 0xFFFFFFFF);
    for (u32 i = 0; i < 64; i++) { cmd(0xA0); R8(S + 0x3000 + i) = i ^ 0x5A; }
    res_check(7, "programmed", w8(S + 0x3004), 0x5D5C5F5E);
    res_check(8, "beside", w8(S + 0x4000), 0x53565000);
    bank(0);
    res_finish();
    for (;;) wait_vblank();
}
