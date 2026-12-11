import { Body, Controller, Get, Put, Req, UseGuards } from '@nestjs/common';
import { Type } from 'class-transformer';
import { IsArray, IsOptional, IsString, ValidateNested } from 'class-validator';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { Participant } from '../entities/participant.entity';
import { WishlistService } from './wishlist.service';

class WishlistItemDto {
  @IsString()
  title: string;

  @IsOptional()
  @IsString()
  link?: string;

  @IsOptional()
  @IsString()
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
