import {
  Injectable,
  CanActivate,
  ExecutionContext,
  ForbiddenException,
} from '@nestjs/common';
import { Participant, ParticipantRole } from '../entities/participant.entity';

@Injectable()
export class AdminGuard implements CanActivate {
  canActivate(context: ExecutionContext): boolean {
    const request = context.switchToHttp().getRequest<{ user?: Participant }>();
    if (!request.user || request.user.role !== ParticipantRole.ADMIN) {
      throw new ForbiddenException('Admin access required');
    }
    return true;
  }
}
