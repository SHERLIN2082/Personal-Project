import {
  ArrayMaxSize,
  ArrayMinSize,
  IsArray,
  IsBoolean,
  IsInt,
  IsNotEmpty,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
} from 'class-validator';

export class MissionDto {
  @IsString() @IsNotEmpty() @MaxLength(255)
  title: string;

  @IsString() @IsNotEmpty() @MaxLength(2000)
  description: string;

  @IsString() @IsNotEmpty() @MaxLength(64)
  category: string;

  @IsInt() @Min(0) @Max(500)
  pointsReward: number;

  @IsOptional() @IsBoolean()
  isActive?: boolean;
}

export class AnnouncementDto {
  @IsString() @IsNotEmpty() @MaxLength(255)
  title: string;

  @IsString() @IsNotEmpty() @MaxLength(3000)
  body: string;

  @IsOptional() @IsInt() @Min(-1000) @Max(1000)
  sortOrder?: number;

  @IsOptional() @IsBoolean()
  isActive?: boolean;
}

export class TriviaDto {
  @IsString() @IsNotEmpty() @MaxLength(500)
  questionText: string;

  @IsArray() @ArrayMinSize(2) @ArrayMaxSize(6)
  @IsString({ each: true }) @IsNotEmpty({ each: true }) @MaxLength(255, { each: true })
  options: string[];

  @IsString() @IsNotEmpty() @MaxLength(255)
  correctOption: string;

  @IsInt() @Min(0) @Max(500)
  pointsReward: number;

  @IsOptional() @IsBoolean()
  isActive?: boolean;
}

export class ActiveDto {
  @IsBoolean()
  isActive: boolean;
}
