import { Body, Controller, Get, Put, Req, UseGuards } from '@nestjs/common';
import { Type } from 'class-transformer';
import {
  ArrayMaxSize,
  IsArray,
  IsIn,
  IsInt,
  IsNotEmpty,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
  ValidateNested,
} from 'class-validator';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { Participant } from '../entities/participant.entity';
import { WishlistService } from './wishlist.service';

class WishlistSpecDto {
  @IsString()
  @MaxLength(40)
  label: string;

  @IsString()
  @MaxLength(120)
  value: string;
}

class WishlistItemDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(120)
  title: string;

  @IsOptional()
  @IsString()
  @MaxLength(60)
  brand?: string;

  @IsOptional()
  @IsArray()
  @ArrayMaxSize(12)
  @ValidateNested({ each: true })
  @Type(() => WishlistSpecDto)
  specs?: WishlistSpecDto[];

  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(20)
  quantity?: number;

  @IsOptional()
  @IsString()
  @MaxLength(40)
  budget?: string;

  @IsOptional()
  @IsIn(['MUST', 'LOVE', 'NICE'])
  priority?: 'MUST' | 'LOVE' | 'NICE';

  @IsOptional()
  @IsString()
  @MaxLength(500)
  link?: string;

  @IsOptional()
  @IsString()
  @MaxLength(300)
  notes?: string;
}

class UpdateWishlistBodyDto {
  @IsOptional()
  @IsString()
  interests?: string;

  @IsOptional()
  @IsString()
  hobbies?: string;

  @IsOptional()
  @IsString()
  favoriteColors?: string;

  @IsOptional()
  @IsString()
  favoriteBrands?: string;

  @IsOptional()
  @IsArray()
  @ArrayMaxSize(25)
  @ValidateNested({ each: true })
  @Type(() => WishlistItemDto)
  items?: WishlistItemDto[];

  @IsOptional()
  @IsString()
  doNotWant?: string;
}

@Controller('wishlist')
@UseGuards(JwtAuthGuard)
export class WishlistController {
  constructor(private readonly wishlistService: WishlistService) {}

  @Get('me')
  async getMyWishlist(@Req() req: { user: Participant }) {
    return this.wishlistService.getMyWishlist(req.user.id);
  }

  @Put('me')
  async updateMyWishlist(
    @Req() req: { user: Participant },
    @Body() dto: UpdateWishlistBodyDto,
  ) {
    return this.wishlistService.updateMyWishlist(req.user.id, dto);
  }

  @Get('child')
  async getChildProfile(@Req() req: { user: Participant }) {
    return this.wishlistService.getChildProfile(req.user.id);
  }
}
