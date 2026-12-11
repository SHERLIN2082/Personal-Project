import { Controller, Get, Req, UseGuards } from '@nestjs/common';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { Participant } from '../entities/participant.entity';
import { PointsService } from '../points/points.service';

@Controller('hall-of-fame')
@UseGuards(JwtAuthGuard)
export class HallOfFameController {
  constructor(private readonly pointsService: PointsService) {}

  @Get()
  async getLeaderboard(@Req() req: { user: Participant }) {
    const [rows, myPoints] = await Promise.all([
      this.pointsService.leaderboard(20),
      this.pointsService.totalFor(req.user.id),
    ]);
    const [myRank, { badges, nextBadge }] = await Promise.all([
      this.pointsService.rankFor(myPoints),
      this.pointsService.badgeProgress(myPoints),
    ]);

    return {
      leaderboard: rows.map((r) => ({
        rank: r.rank,
        name: r.name,
        category: r.category,
        points: r.points,
        isMe: r.id === req.user.id,
      })),
      me: { rank: myRank, points: myPoints, nextBadge },
      badges,
      // Kept for older app builds.
      myBadges: badges.filter((b) => b.unlocked),
    };
  }
}
