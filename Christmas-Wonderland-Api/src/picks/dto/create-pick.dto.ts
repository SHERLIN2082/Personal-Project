import { IsInt, IsPositive } from 'class-validator';

export class CreatePickDto {
  @IsInt()
  @IsPositive()
  receiverId: number;
}
