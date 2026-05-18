#include "contiki.h"
#include "sys/etimer.h"
#include "sys/log.h"
#include "dev/leds.h"

#include "oad_layout.h"

#define LOG_MODULE "bad-fw"
#define LOG_LEVEL LOG_LEVEL_INFO

PROCESS(broken_firmware_process, "BIL304 deliberately broken OAD user firmware");
AUTOSTART_PROCESSES(&broken_firmware_process);

PROCESS_THREAD(broken_firmware_process, ev, data)
{
  static struct etimer timer;
  static unsigned long tick;

  PROCESS_BEGIN();

  LOG_INFO("[BROKEN-FW] unexpected boot; BIM should have rejected this image\n");
  LOG_INFO("[BROKEN-FW] marker=0xBADF00D entry=0x%08lx slot=0x%08lx\n",
           (unsigned long)OAD_USER_ENTRY,
           (unsigned long)OAD_USER_IMAGE_BASE);

  etimer_set(&timer, CLOCK_SECOND);

  while(1) {
    PROCESS_WAIT_EVENT_UNTIL(ev == PROCESS_EVENT_TIMER && data == &timer);
    tick++;
    LOG_INFO("[BROKEN-FW] unexpected heartbeat %lu; fallback test failed\n", tick);
    leds_toggle(LEDS_RED | LEDS_GREEN);
    etimer_reset(&timer);
  }

  PROCESS_END();
}
