import { ForbiddenException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import { AuthService } from './auth.service';
import { ParticipantCategory, ParticipantRole } from '../entities/participant.entity';

function leanExec(value: unknown) {
  return {
    lean: () => ({
      exec: async () => value,
    }),
  };
}

describe('AuthService', () => {
  let authService: AuthService;
  let mockParticipantModel: { findOne: jest.Mock };
  let mockJwtService: { signAsync: jest.Mock };

  beforeEach(() => {
    const mockConfig = {
      getOrThrow: jest.fn((key: string) => {
        if (key === 'GOOGLE_CLIENT_ID') return 'test-client-id';
        if (key === 'ALLOWED_EMAIL_DOMAIN') return 'company.com';
        return '';
      }),
    } as unknown as ConfigService;

    mockJwtService = {
      signAsync: jest.fn().mockResolvedValue('signed-jwt-token'),
    };

    mockParticipantModel = {
      findOne: jest.fn(),
    };

    authService = new AuthService(
      mockConfig,
      mockJwtService as unknown as JwtService,
      mockParticipantModel as any,
    );
  });

  it('rejects personal gmail.com accounts with 403', async () => {
    jest
      .spyOn((authService as any).oauthClient, 'verifyIdToken')
      .mockResolvedValue({
        getPayload: () => ({
          email: 'user@gmail.com',
          email_verified: true,
        }),
      });

    await expect(authService.verifyGoogleMobileToken('tok')).rejects.toThrow(
      ForbiddenException,
    );
  });

  it('rejects unverified emails with 403', async () => {
    jest
      .spyOn((authService as any).oauthClient, 'verifyIdToken')
      .mockResolvedValue({
        getPayload: () => ({
          email: 'alice@company.com',
          email_verified: false,
          hd: 'company.com',
        }),
      });

    await expect(authService.verifyGoogleMobileToken('tok')).rejects.toThrow(
      ForbiddenException,
    );
  });

  it('rejects mismatched hd claim with 403', async () => {
    jest
      .spyOn((authService as any).oauthClient, 'verifyIdToken')
      .mockResolvedValue({
        getPayload: () => ({
          email: 'alice@company.com',
          email_verified: true,
          hd: 'other.com',
        }),
      });

    await expect(authService.verifyGoogleMobileToken('tok')).rejects.toThrow(
      ForbiddenException,
    );
  });

  it('rejects unlisted office emails with 403', async () => {
    jest
      .spyOn((authService as any).oauthClient, 'verifyIdToken')
      .mockResolvedValue({
        getPayload: () => ({
          email: 'unknown@company.com',
          email_verified: true,
          hd: 'company.com',
        }),
      });
    mockParticipantModel.findOne.mockReturnValue(leanExec(null));

    await expect(authService.verifyGoogleMobileToken('tok')).rejects.toThrow(
      ForbiddenException,
    );
  });

  it('issues JWT for valid listed office email', async () => {
    jest
      .spyOn((authService as any).oauthClient, 'verifyIdToken')
      .mockResolvedValue({
        getPayload: () => ({
          email: 'alice@company.com',
          email_verified: true,
          hd: 'company.com',
        }),
      });
    mockParticipantModel.findOne.mockReturnValue(
      leanExec({
        id: 1,
        name: 'Alice',
        email: 'alice@company.com',
        category: ParticipantCategory.EMPLOYEE,
        role: ParticipantRole.USER,
      }),
    );

    const result = await authService.verifyGoogleMobileToken('tok');
    expect(result.accessToken).toBe('signed-jwt-token');
    expect(result.user.name).toBe('Alice');
  });
});
