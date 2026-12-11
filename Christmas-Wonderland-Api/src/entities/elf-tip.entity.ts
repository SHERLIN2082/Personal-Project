import { Entity, PrimaryGeneratedColumn, Column } from 'typeorm';

@Entity('elf_tips')
export class ElfTip {
  @PrimaryGeneratedColumn()
  id: number;

  @Column({ name: 'screen_key', type: 'varchar', length: 64 })
  screenKey: string;

  @Column({ name: 'tip_text', type: 'varchar', length: 500 })
  tipText: string;

  @Column({ name: 'is_active', type: 'boolean', default: true })
  isActive: boolean;
}
