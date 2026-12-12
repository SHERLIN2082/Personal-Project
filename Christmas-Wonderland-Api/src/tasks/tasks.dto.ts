import {
  ArrayMaxSize,
  ArrayMinSize,
  IsArray,
  IsBoolean,
  IsDateString,
  IsEnum,
  IsInt,
  IsNotEmpty,
  IsNotIn,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
  ValidateIf,
} from 'class-validator';
import { TaskAudience } from '../entities/admin-task.entity';

/** What a Secret Santa can set for their child: points are fixed. */
export class CreateSantaTaskDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(150)
  title: string;

  @IsOptional()
  @IsString()
  @MaxLength(1000)
  description?: string;

  @IsOptional()
  @IsDateString()
  dueAt?: string;
}

export class CreateTaskDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(150)
  title: string;

  @IsOptional()
  @IsString()
  @MaxLength(2000)
  description?: string;

  @IsInt()
  @Min(0)
  @Max(500)
  pointsReward: number;

  @IsOptional()
  @IsDateString()
  dueAt?: string;

  @IsEnum(TaskAudience)
  @IsNotIn([TaskAudience.SANTA], { message: 'Santa tasks are created from My Child' })
  audience: TaskAudience;

  /** Required when audience is PEOPLE. */
  @ValidateIf((o: CreateTaskDto) => o.audience === TaskAudience.PEOPLE)
  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(1000)
  @IsInt({ each: true })
  participantIds?: number[];

  /** Email the assignees about the new task (default true). */
  @IsOptional()
  @IsBoolean()
  notify?: boolean;
}
