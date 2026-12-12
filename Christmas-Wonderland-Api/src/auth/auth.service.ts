import {
  Injectable,
  ForbiddenException,
  UnauthorizedException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import { InjectModel } from '@nestjs/mongoose';
import { OAuth2Client } from 'google-auth-library';
import { Model } from 'mongoose';
import { Participant, ParticipantDocument } from '../entities/participant.entity';

@Injectable()
export class AuthService {
  private readonly oauthClient: OAuth2Client;
  private readonly googleClientId: string;
  private readonly allowedDomain: string;

  constructor(
    private readonly configService: ConfigService,
    private readonly jwtService: JwtService,
    @InjectModel(Participant.name)
    private readonly participantModel: Model<ParticipantDocument>,
  ) {
    this.googleClientId = this.configService.getOrThrow<string>('GOOGLE_CLIENT_ID');
    this.allowedDomain = this.configService
      .getOrThrow<string>('ALLOWED_EMAIL_DOMAIN')
      .toLowerCase()
      .trim();
    this.oauthClient = new OAuth2Client(this.googleClientId);
  }

  async verifyGoogleMobileToken(idToken: string): Promise<{
    accessToken: string;
    user: { id: number; name: string; category: string; role: string };
  }> {
    let payload;
    try {
      const ticket = await this.oauthClient.verifyIdToken({
        idToken,
        audience: this.googleClientId,
      });
      payload = ticket.getPayload();
    } catch {
      throw new UnauthorizedException('Invalid Google ID token');
    }

    if (!payload || !payload.email || payload.email_verified !== true) {
      throw new ForbiddenException('Please sign in with your office email');
    }

    const email = payload.email.toLowerCase().trim();
    const emailDomain = email.split('@')[1] ?? '';
    const hdClaim = payload.hd?.toLowerCase().trim();

    if (emailDomain !== this.allowedDomain || hdClaim !== this.allowedDomain) {
      throw new ForbiddenException('Please sign in with your office email');
    }

    const participant = await this.participantModel.findOne({ email }).lean().exec();

    if (!participant) {
      throw new ForbiddenException(
        'Your office email is not registered for Secret Santa',
      );
    }

    const accessToken = await this.jwtService.signAsync({
      sub: participant.id,
      email: participant.email,
      role: participant.role,
      name: participant.name,
    });

    return {
      accessToken,
      user: {
        id: participant.id,
        name: participant.name,
        category: participant.category,
        role: participant.role,
      },
    };
  }
}
