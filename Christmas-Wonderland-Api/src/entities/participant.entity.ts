import { Entity, PrimaryGeneratedColumn, Column } from 'typeorm';

export enum ParticipantCategory {
  EMPLOYEE = 'Employee',
  CONSULTANT = 'Consultant',
  INTERN = 'Intern',
}

export enum ParticipantRole {
  USER = 'user',
  ADMIN = 'admin',
}

@Entity('participants')
export class Participant {
  @PrimaryGeneratedColumn()
  id: number;

  @Column({ type: 'varchar', length: 255 })
  name: string;

  /**
   * Office email used for Google sign-in. Null for people added without one:
   * they can still be drawn as someone's child, but can't sign in.
   */
  @Column({ type: 'varchar', length: 255, unique: true, nullable: true })
  email: string | null;

  @Column({
    type: 'enum',
    enum: ParticipantCategory,
  })
  category: ParticipantCategory;

  @Column({ name: 'emp_id', type: 'varchar', length: 64, nullable: true })
  empId: string | null;

  @Column({
    type: 'enum',
    enum: ParticipantRole,
    default: ParticipantRole.USER,
  })
  role: ParticipantRole;
}
