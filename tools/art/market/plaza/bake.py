"""Rebuild only the plaza assets. No map or source images are read or edited."""
import fittings
import gardens
import ground
import stalls


def main():
    ground.court(True)
    ground.court(False)
    ground.lane()
    fittings.well()
    fittings.lantern()
    fittings.banner()
    fittings.bed()
    fittings.garland()
    fittings.notice()
    gardens.lilac()
    gardens.verges()
    gardens.apron()
    gardens.seat()
    gardens.edge()
    stalls.stall("sea", stalls.INDIGO, 28)
    stalls.stall("fruit", ground.TEAL, 65)
    stalls.stall("flower", stalls.BERRY, 87)
    stalls.stall("grill", ground.OAK, 22)


if __name__ == "__main__":
    main()
