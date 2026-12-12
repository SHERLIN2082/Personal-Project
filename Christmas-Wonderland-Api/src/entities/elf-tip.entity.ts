import { Prop, Schema, SchemaFactory } from '@nestjs/mongoose';
import { HydratedDocument } from 'mongoose';

@Schema({ collection: 'elf_tips' })
export class ElfTip {
  @Prop({ type: Number, required: true, unique: true })
  id: number;

  @Prop({ type: String, required: true, maxlength: 64 })
  screenKey: string;

  @Prop({ type: String, required: true, maxlength: 500 })
  tipText: string;

  @Prop({ type: Boolean, default: true })
  isActive: boolean;
}

export type ElfTipDocument = HydratedDocument<ElfTip>;
export const ElfTipSchema = SchemaFactory.createForClass(ElfTip);
